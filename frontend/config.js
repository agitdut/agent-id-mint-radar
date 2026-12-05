// Network + contract configuration for the Agent ID Mint Radar dApp.
// Testnet addresses are filled in after the Chapel deployment (see DEPLOY.md).
// Mainnet radar deploys only with the user's explicit approval — until then it is null
// and the frontend runs in read-only mode (leads + Agent ID check on mainnet still work).
const CONFIG = {
  defaultChainId: 97,
  chains: {
    97: {
      name: "BNB Smart Chain Testnet (Chapel)",
      rpcUrl: "https://data-seed-prebsc-1-s1.binance.org:8545",
      explorer: "https://testnet.bscscan.com",
      // Mock registry + radar, deployed on Chapel (deployments/chapel.json).
      registry: null, // e.g. "0x..."
      radar: null, // e.g. "0x..."
    },
    56: {
      name: "BNB Smart Chain",
      rpcUrl: "https://bsc-dataseed.binance.org",
      explorer: "https://bscscan.com",
      // Official SPACE ID Agent ID registry (verified on-chain 5 Dec 2026:
      // balanceOf(0x9187...16b0) = 1, handleOf = "agit").
      registry: "0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F",
      radar: null, // mainnet radar — deploys only with user approval
    },
  },
};

// Minimal ABIs (verified selectors, no full artifacts needed in the browser).
const REGISTRY_ABI = [
  "function balanceOf(address wallet) view returns (uint256)",
  "function handleOf(address wallet) view returns (string)",
];
const RADAR_ABI = [
  "function checkIn()",
  "function holdsAgentId(address wallet) view returns (bool)",
  "function agentHandle(address wallet) view returns (string)",
  "function checkInStats(address wallet) view returns (uint256 count, uint256 streak, uint256 lastDay, bytes32 handleHash)",
  "function scoutLevel(address wallet) view returns (uint256)",
  "function totalCheckIns() view returns (uint256)",
  "function uniqueAgents() view returns (uint256)",
  "function getActiveLeads() view returns (tuple(string name, address target, string mintFn, uint64 addedAt, bool active)[])",
  "function leadCount() view returns (uint256)",
];
const SCOUT_NAMES = ["No badge yet", "Scout", "Ranger", "Pathfinder", "Radar Master"];
const SCOUT_NEED = [0, 1, 3, 7, 14];
