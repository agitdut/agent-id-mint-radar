# Deploy guide — Agent ID Mint Radar

## 0. Deployer wallets

| Purpose | Wallet | Key location |
|---|---|---|
| Testnet (Chapel) | `0xb9156e80f9722efC19212bDbBE18707a14f234Ea` (fresh burner, generated 5 Dec 2026 with `cast wallet new`) | `~/.config/agent-id-mint-radar/deployer.key` (mode 600, **never** committed, never printed) |
| Mainnet | TBD — the user's own deployer, only with explicit approval | user-controlled |

Never put a mainnet private key in this repo, in chat, or in an environment file that gets committed.

## 1. BSC Testnet (Chapel, chain 97) — in progress

**Status 5 Dec 2026 ~18:40 WIB: BLOCKED on faucet funding.** The burner wallet holds 0 tBNB. All public tBNB faucets are captcha-gated (official faucet at https://www.bnbchain.org/en/testnet-faucet uses hCaptcha; Chainstack and QuickNode faucets too). This step needs a human in a browser.

**Unblock (human, ~2 minutes):**

1. Open https://www.bnbchain.org/en/testnet-faucet in a browser.
2. Paste the testnet deployer address: `0xb9156e80f9722efC19212bDbBE18707a14f234Ea`
3. Solve the captcha and submit. The faucet sends 0.1 tBNB (enough for both contract deploys + a few test check-ins).
4. Confirm: `cast balance 0xb9156e80f9722efC19212bDbBE18707a14f234Ea --rpc-url https://data-seed-prebsc-1-s1.binance.org:8545`

**Deploy (agent, after funding):**

```bash
cd ~/workspace/agent-id-mint-radar-src
export PRIVATE_KEY=$(cat ~/.config/agent-id-mint-radar/deployer.key)
export PATH="$HOME/.foundry/bin:$PATH"
forge script script/DeployTestnet.s.sol \
  --rpc-url https://data-seed-prebsc-1-s1.binance.org:8545 \
  --broadcast
```

This deploys `MockAgentIdRegistry` first, then `AgentMintRadar` pointing at it, and writes
`deployments/chapel.json` with both addresses.

**Verify source on Sourcify (no API key needed):**

```bash
forge verify-contract --chain-id 97 --verifier sourcify \
  <RADAR_ADDRESS> src/AgentMintRadar.sol:AgentMintRadar
forge verify-contract --chain-id 97 --verifier sourcify \
  <MOCK_ADDRESS> src/MockAgentIdRegistry.sol:MockAgentIdRegistry
```

**Smoke-test the full loop (testnet only):**

```bash
# 1. Register a test Agent ID in the mock (free, from any wallet — use the burner):
cast send <MOCK_ADDRESS> "register(string)" "test-agit" \
  --rpc-url https://data-seed-prebsc-1-s1.binance.org:8545 \
  --private-key "$PRIVATE_KEY"
# 2. Preview the check-in first (read-only simulation):
cast call <RADAR_ADDRESS> "holdsAgentId(address)(bool)" <BURNER_ADDRESS> \
  --rpc-url https://data-seed-prebsc-1-s1.binance.org:8545
# 3. Check in (value 0):
cast send <RADAR_ADDRESS> "checkIn()" \
  --rpc-url https://data-seed-prebsc-1-s1.binance.org:8545 \
  --private-key "$PRIVATE_KEY"
# 4. Confirm on-chain:
cast call <RADAR_ADDRESS> "checkInStats(address)(uint256,uint256,uint256,bytes32)" <BURNER_ADDRESS> \
  --rpc-url https://data-seed-prebsc-1-s1.binance.org:8545
```

Then fill the deployed addresses into `frontend/config.js` (`chains[97].registry` / `chains[97].radar`)
and update `deployments/chapel.json` in the repo.

## 2. BNB Chain mainnet (chain 56) — MANUAL, needs user approval

**Do not run this without the user explicitly saying so.** The script dry-runs (simulates) unless
`--broadcast` is passed, and it refuses to run on any chain other than 56.

```bash
cd ~/workspace/agent-id-mint-radar-src
export PRIVATE_KEY=<mainnet deployer key — user-controlled, never stored in the repo>
export PATH="$HOME/.foundry/bin:$PATH"
# Dry-run first (no broadcast):
forge script script/DeployMainnet.s.sol --rpc-url https://bsc-dataseed.binance.org
# Only after the user approves the dry-run, broadcast:
forge script script/DeployMainnet.s.sol --rpc-url https://bsc-dataseed.binance.org --broadcast
```

The mainnet deployment uses the official registry `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F`
— no mock. After deploy:

```bash
forge verify-contract --chain-id 56 --verifier sourcify \
  <RADAR_ADDRESS> src/AgentMintRadar.sol:AgentMintRadar
```

Then seed the first leads from the curator wallet (one `addLead` per lead in `frontend/leads.json`):

```bash
cast send <RADAR_ADDRESS> "addLead(string,address,string)" \
  "DinoAgent Eggs" 0x7dF7fD03bD5b7a024B1341849AaD14758f12a4A8 "claimFree()" \
  --rpc-url https://bsc-dataseed.binance.org --private-key "$PRIVATE_KEY"
```

… and set `chains[56].radar` in `frontend/config.js`.

## 3. Frontend hosting

The frontend is static (`frontend/`). Any static host works; GitHub Pages from this repo is the
simplest: Settings → Pages → deploy from branch → `/frontend`. No build step, no secrets.
