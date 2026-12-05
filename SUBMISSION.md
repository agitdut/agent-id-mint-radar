# Submission — Agent ID Mint Radar (Binance Agent ID Hackathon, Innovation Award)

## Project description

**Agent ID Mint Radar** is a dApp for Agent ID holders on BNB Chain that answers one question: *which free mints are actually real right now?* Free mints are scattered across project sites, X posts, and aggregators, and most "free" leads are stale, quietly paid, or never verified. The Radar curates them the way an auditor would — by reading each project's own site and verified contract source, then simulating the exact mint call with value 0 on-chain — and publishes only the leads that pass. On top of the radar, any Agent ID holder can check in once a day for free (gas only). Check-ins are recorded on-chain with a streak and a Scout level, giving the community a living, auditable count of real Agent ID activity — and giving the Radar itself a verifiable user base. No tokens are distributed and the contract never holds funds.

## How it works

1. **Curated leads, verified three ways.** An autonomous sweep (running daily since October) reads each candidate project's site/config, reads its verified source on Sourcify, and simulates the exact price-0 mint call from the curator wallet on multiple public RPCs. A lead is listed only if all three pass. 16 leads are live at submission time, including DinoAgent Eggs, AgentVouch Badge, and Forge Miners v2.
2. **Agent ID-gated check-in.** The contract calls the official SPACE ID Agent ID registry (`balanceOf > 0` = holds an Agent ID, `handleOf` = the handle). One check-in per wallet per UTC day, value 0, gas only. Each check-in emits an event, so the count of distinct Agent ID addresses is publicly auditable. Streaks and Scout levels (Scout → Ranger → Pathfinder → Radar Master) are derived from lifetime check-ins — a reputation record, not a token.
3. **Safe by construction.** The contract has no payable functions, no withdraw, no selfdestruct, and no upgrade path. The only privileged role is a curator who can add or deactivate leads and hand over curatorship; the curator cannot touch check-ins or funds (there are none). Registry calls fail closed: a missing or reverting registry blocks check-in instead of letting non-holders through. The frontend simulates every check-in (preview) before sending.

## The 30-Agent-ID-addresses plan

The hackathon requires a live product with at least 30 Agent ID addresses interacting with the contract during the submission period. The interaction is the **free daily check-in** — deliberately the cheapest possible on-chain action (value 0, gas only, one click, no approval, no permit). Why people will do it:

- **It pays off immediately.** Every check-in unlocks the day's verified free-mint leads in one place — the check-in is the key to the radar, and the leads themselves are worth real NFTs (free eggs, badges, miners).
- **Streaks and Scout levels.** Daily check-ins build a visible streak and level that persist on-chain — a lightweight status game with no cost beyond gas.
- **Zero risk to try.** No token approval, no BNB spent, no wallet permission beyond the transaction itself. The preview shows value 0 before anything is sent.

Rally channels (starting 6 Dec 2026):

1. **X post from @jettzzs37** — the builder's account in the Agent ID scene — announcing the radar + the first 16 verified leads, with a direct link to the dApp and the check-in. Follow-up posts as the unique-Agent count climbs toward 30.
2. **Agent ID community groups** (Telegram/X) — the same communities where the builder's hourly tracked-wallet watch and daily lead sweeps already circulate; the radar is the public face of that existing work.
3. **Direct outreach to tracked Agent ID wallets** — the builder tracks the top Agent ID wallets' mint activity daily; those wallets are the natural first 30 check-ins (they already mint free Agent ID-gated drops every day).
4. **Build-in-public updates** — daily count posts ("12/30 Agent IDs checked in") to create a visible finish line.

## Links

- Repo: https://github.com/agitdut/agent-id-mint-radar
- Testnet deployment: BSC Testnet (Chapel) — see `deployments/chapel.json` once funded (faucet-gated, in progress)
- Mainnet deployment: BNB Chain, script ready in `script/DeployMainnet.s.sol` (manual, after approval)
- Lead list: `frontend/leads.json` (16 verified leads, 5 Dec 2026)
- Contract: `src/AgentMintRadar.sol` — 15/15 Foundry tests pass
