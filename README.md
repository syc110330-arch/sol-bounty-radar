# sol-bounty-radar

A lightweight, **zero-dependency**, **read-only** Solana bounty scanner and wallet balance checker built with pure PowerShell.

- No API keys required
- Never handles private keys or seed phrases
- Filters live **Superteam Earn** bounties by minimum USD reward (default `$40+`, no upper cap)
- Deduplicates already-seen bounties via local JSON state
- Checks public Solana wallet **SOL** and **USDC (SPL)** balances via official mainnet RPC

## Quick Start

```powershell
# Scan live bounties >= $40 (default)
./sol-bounty-radar.ps1

# Custom minimum reward and optional HTTP proxy
./sol-bounty-radar.ps1 -MinReward 100 -Proxy "http://127.0.0.1:7897"

# Check public Solana wallet balances (read-only)
./sol-bounty-radar.ps1 -Wallet "YOUR_PUBLIC_SOLANA_ADDRESS"
```

## Parameters

| Parameter | Default | Description |
|---|---|---|
| `-MinReward` | `40` | Minimum bounty reward amount in USD/token units (no upper cap) |
| `-Wallet` | `""` | Optional public Solana address to query SOL & USDC balance |
| `-Proxy` | `""` | Optional HTTP/HTTPS proxy URL (e.g. `http://127.0.0.1:7897`) |
| `-StateFile` | `./seen_bounties.json` | Local deduplication file |
| `-AgentOnly` | `false` | Show only `AGENT_ALLOWED` / `AGENT_ONLY` listings |

## License

MIT
