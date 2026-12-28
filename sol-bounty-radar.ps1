param(
    [double]$MinReward = 40,
    [string]$Wallet = "",
    [string]$Proxy = "",
    [string]$StateFile = "",
    [switch]$AgentOnly
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $StateFile) {
    $StateFile = Join-Path $scriptDir "seen_bounties.json"
}

$USDC_MINT_MAINNET = "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v"
$SOLANA_RPC = "https://api.mainnet-beta.solana.com"

function Invoke-CurlJson {
    param(
        [string]$Url,
        [string]$Method = "GET",
        [string]$Body = ""
    )
    $argsList = @("-sL", "-m", "15")
    if ($Proxy) { $argsList += @("-x", $Proxy) }
    if ($Method -eq "POST") {
        $argsList += @("-X", "POST", "-H", "Content-Type: application/json", "-d", $Body)
    }
    $argsList += $Url
    $raw = & curl.exe @argsList
    if (-not $raw) {
        throw "Empty response from $Url"
    }
    return ($raw | ConvertFrom-Json)
}

function Get-SolanaWalletSummary {
    param([string]$Address)
    if ($Address -notmatch '^[1-9A-HJ-NP-Za-km-z]{32,44}$') {
        throw "Invalid Solana public address format: $Address"
    }
    $solReq = @{ jsonrpc = "2.0"; id = 1; method = "getBalance"; params = @($Address) } | ConvertTo-Json -Compress
    $solRes = Invoke-CurlJson -Url $SOLANA_RPC -Method "POST" -Body $solReq
    $solLamports = [double]($solRes.result.value)
    $solBalance = [Math]::Round($solLamports / 1e9, 6)

    $usdcReq = @{
        jsonrpc = "2.0"
        id = 2
        method = "getTokenAccountsByOwner"
        params = @(
            $Address,
            @{ mint = $USDC_MINT_MAINNET },
            @{ encoding = "jsonParsed" }
        )
    } | ConvertTo-Json -Depth 5 -Compress
    $usdcRes = Invoke-CurlJson -Url $SOLANA_RPC -Method "POST" -Body $usdcReq
    $usdcBalance = 0.0
    foreach ($acct in $usdcRes.result.value) {
        $amt = $acct.account.data.parsed.info.tokenAmount.uiAmount
        if ($amt) { $usdcBalance += [double]$amt }
    }
    return [PSCustomObject]@{
        Address = $Address
        SOL     = $solBalance
        USDC    = [Math]::Round($usdcBalance, 4)
    }
}

$seen = New-Object 'System.Collections.Generic.HashSet[string]'
if (Test-Path $StateFile) {
    try {
        $parsed = Get-Content $StateFile -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($entry in $parsed) {
            if ($entry -is [string] -and $entry.Length -gt 0) {
                [void]$seen.Add($entry)
            }
        }
    } catch { }
}

if ($Wallet) {
    Write-Output "=== Solana Read-Only Wallet Check ==="
    try {
        $ws = Get-SolanaWalletSummary -Address $Wallet
        Write-Output "Address : $($ws.Address)"
        Write-Output "SOL     : $($ws.SOL)"
        Write-Output "USDC    : $($ws.USDC)"
    } catch {
        Write-Output "Wallet check error: $($_.Exception.Message)"
    }
    Write-Output ""
}

$now = [DateTime]::UtcNow
$nowLocal = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
$items = Invoke-CurlJson -Url "https://superteam.fun/api/listings?take=100"

$matched = @()
$newItems = @()
foreach ($it in $items) {
    if ($it.status -ne "OPEN") { continue }
    if (-not $it.deadline) { continue }
    $dl = [DateTime]$it.deadline
    if ($dl -le $now) { continue }
    $reward = [double]($it.rewardAmount)
    if ($reward -lt $MinReward) { continue }
    if ($AgentOnly -and $it.agentAccess -eq "HUMAN_ONLY") { continue }

    $subs = [int]($it.'_count'.Submission)
    $key = "superteam:$($it.id)"
    $obj = [PSCustomObject]@{
        Key      = $key
        Access   = $it.agentAccess
        Reward   = $reward
        Token    = $it.token
        Subs     = $subs
        Deadline = $dl.ToString("yyyy-MM-dd")
        Title    = $it.title
        Url      = "https://superteam.fun/earn/listing/$($it.slug)"
    }
    $matched += $obj
    if (-not $seen.Contains($key)) {
        $newItems += $obj
        [void]$seen.Add($key)
    }
}

Write-Output "=== Superteam Earn Live Scan ($nowLocal) ==="
Write-Output "Filter   : Reward >= `$$MinReward (no upper cap) | AgentOnly=$($AgentOnly.IsPresent)"
Write-Output "Matched  : $($matched.Count) | New: $($newItems.Count)"
Write-Output "-----------------------------------------"

if ($newItems.Count -gt 0) {
    foreach ($n in ($newItems | Sort-Object Subs)) {
        Write-Output "[NEW][$($n.Access)] $($n.Reward) $($n.Token) | subs=$($n.Subs) | dl=$($n.Deadline) | $($n.Title)"
        Write-Output "  -> $($n.Url)"
    }
    @($seen | Sort-Object) | ConvertTo-Json | Set-Content -Path $StateFile -Encoding UTF8
} else {
    Write-Output "No new qualifying bounties."
}
