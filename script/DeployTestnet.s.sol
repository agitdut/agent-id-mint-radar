// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {AgentMintRadar} from "../src/AgentMintRadar.sol";
import {MockAgentIdRegistry} from "../src/MockAgentIdRegistry.sol";

/// @notice Deploy AgentMintRadar + MockAgentIdRegistry to BSC Testnet (Chapel, chain 97).
/// @dev Run: PRIVATE_KEY=<testnet burner key, never mainnet>
///      forge script script/DeployTestnet.s.sol --rpc-url https://data-seed-prebsc-1-s1.binance.org:8545 --broadcast
///      The burner key must hold tBNB (BSC testnet faucet). It is a throwaway test key.
contract DeployTestnet is Script {
    function run() external {
        require(block.chainid == 97, "testnet only: chain 97 Chapel");
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerKey);
        console.log("Deployer:", deployer);
        console.log("Balance (tBNB wei):", deployer.balance);

        vm.startBroadcast(deployerKey);
        MockAgentIdRegistry registry = new MockAgentIdRegistry();
        AgentMintRadar radar = new AgentMintRadar(address(registry));
        vm.stopBroadcast();

        console.log("MockAgentIdRegistry:", address(registry));
        console.log("AgentMintRadar:", address(radar));
        console.log("Curator:", radar.curator());

        string memory json = string.concat(
            '{"network":"bsc-testnet","chainId":97,',
            '"mockAgentIdRegistry":"',
            vm.toString(address(registry)),
            '","agentMintRadar":"',
            vm.toString(address(radar)),
            '","curator":"',
            vm.toString(radar.curator()),
            '"}'
        );
        vm.writeFile("deployments/chapel.json", json);
        console.log("Wrote deployments/chapel.json");
    }
}
