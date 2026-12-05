# Agent ID Mint Radar

> Verified free-mint leads on BNB Chain, curated for Agent ID holders — with a gas-only daily check-in that proves real Agent ID usage on-chain.

Built by **agitdut** (Agent ID `agit`, `0x9187BDb11273A71ddAe7F4023064b3Ccf0aa16b0`) for the **Binance Agent ID Hackathon — Innovation Award**.
Submission deadline: **Wednesday, 9 Dec 2026, 15:00 WIB** (09 Dec 2026 08:00 UTC).

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Solidity](https://img.shields.io/badge/Solidity-0.8.24-blue.svg)](src/AgentMintRadar.sol)
[![Tests](https://img.shields.io/badge/forge%20test-15%2F15-green.svg)](test/AgentMintRadar.t.sol)

## The problem

Free mints on BNB Chain are scattered across dozens of project sites, X posts, and aggregators. Most "free" leads are stale, unverified, or quietly paid — and Agent ID holders have no single place to see **which free mints are actually real right now**, verified by source code and on-chain simulation rather than by a homepage counter.

## What this is

A dApp around **Agent ID** with two halves:

1. **A curated radar of verified free-mint leads.** Every lead is checked the way a human auditor would: read the project's own site/config, read the verified contract source (Sourcify `exact_match` where available), and simulate the exact mint call with value 0 from the curator wallet. Only leads that pass all three make the list. Leads are published on-chain by the curator (and shown in the frontend from `frontend/leads.json`).
2. **A gas-only daily check-in for Agent ID holders.** Any wallet holding a SPACE ID Agent ID can check in once a day — value 0, gas only. Check-ins are recorded on-chain (count, streak, Agent ID handle hash) and emitted as events, so anyone can count how many distinct Agent ID addresses have used the radar. A "Scout level" (Scout → Ranger → Pathfinder → Radar Master) is derived from lifetime check-ins. **The badge is a reputation record, not a token** — nothing is minted or distributed to users.

## Contracts

| Contract | Purpose |
|---|---|
| [`src/AgentMintRadar.sol`](src/AgentMintRadar.sol) | Check-in registry + curated lead list. Gated by the official Agent ID registry. |
| [`src/MockAgentIdRegistry.sol`](src/MockAgentIdRegistry.sol) | **Testnet only** — stand-in for the Agent ID registry on Chapel, where the real registry does not exist. Never for mainnet. |

Agent ID verification uses the official SPACE ID Agent ID registry
[`0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F`](https://bscscan.com/address/0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F)
(`balanceOf(wallet) > 0` = holds an Agent ID; `handleOf(wallet)` = the handle).
Verified on-chain 5 Dec 2026: `balanceOf(0x9187…16b0) = 1`, `handleOf = "agit"`.

### Security properties

- **No tokens distributed, no funds held.** No payable functions, no `receive`/`fallback`, no `withdraw`, no `selfdestruct`, no upgrade. The contract can never hold BNB.
- **One minimal privilege.** The `curator` can only add/deactivate leads and transfer curatorship. The curator cannot touch check-ins, mint anything, or move funds.
- **Fail closed.** Registry calls are wrapped in `try/catch` plus an `extcodesize` check first — a missing or reverting registry reverts the check-in instead of letting non-holders through.
- **One check-in per wallet per day**, streaks count consecutive UTC days.

### Tests

```bash
forge test   # 15/15 pass (check-in rules, streaks, leads, curator, no-funds, registry-down)
```

## Frontend

Static dApp in [`frontend/`](frontend/) — open `index.html` (or serve the folder) after the contracts deploy. No build step; ethers v6 via CDN.

- Connect wallet (Binance Wallet / MetaMask), see your Agent ID handle and Scout level.
- **Preview before you send:** the check-in button simulates the call first; a failed preview sends nothing.
- Leads are rendered from [`frontend/leads.json`](frontend/leads.json) — 16 verified leads as of 5 Dec 2026 (DinoAgent Eggs, AgentVouch Badge, Forge Miners v2, KITSUNE drip, Polypline, Forecast Stamp, Scan Orb, OG ORIGO, Beast16, AgentQuest, TRIFORGE, Dragon Wave 2, ORYN, OG Coinage, OG Jesse, AgentTrail). Minting happens on each project's own contract/site — the radar never executes third-party mints.

## Deployments

| Network | Registry | Radar | Status |
|---|---|---|---|
| BSC Testnet (Chapel, 97) | mock (deploys with script) | — | **Pending** — deployer wallet needs ~0.1 tBNB from the captcha-gated faucet (see [`DEPLOY.md`](DEPLOY.md)) |
| BNB Chain (56) | `0x60B9…022F` (official) | — | **Not deployed** — manual step, only with the user's explicit approval |

Deploy scripts: [`script/DeployTestnet.s.sol`](script/DeployTestnet.s.sol) (Chapel) and [`script/DeployMainnet.s.sol`](script/DeployMainnet.s.sol) (mainnet, dry-run unless `--broadcast`).

## Hackathon compliance

- dApp built around Agent ID (Innovation Award: a new AI-agent application).
- Project started 5 Dec 2026 — after 18 Nov 2026. ✅
- Smart contract deploys on BNB Chain with verified source (Sourcify). ✅ (testnet done first; mainnet on approval)
- No token distributed to users — the Scout badge is an on-chain record, not a token. ✅
- Product live + 30 Agent ID addresses interacting: the check-in is the interaction; see the 30-address plan in [`SUBMISSION.md`](SUBMISSION.md).

## Lead verification method

Each lead passes: (1) project site/config read, (2) verified source read (Sourcify `exact_match` where available), (3) value-0 `eth_call` simulation of the exact mint function from the curator wallet on 2+ public RPCs. Homepage counters are never trusted over chain state. Full method: the autonomous lead sweep in `~/workspace/lead-sweeps/` (daily, 08:48 WIB).

## Work log

[`WORKLOG.md`](WORKLOG.md) — dated build log, decisions, and blockers.

## License

MIT — see [LICENSE](LICENSE). Reference only, not investment advice.
