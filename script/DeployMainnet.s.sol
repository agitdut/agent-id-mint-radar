// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {AgentMintRadar} from "../src/AgentMintRadar.sol";

/// @notice Deploy AgentMintRadar to BNB Chain MAINNET (chain 56) against the official
///         SPACE ID Agent ID registry.
/// @dev MANUAL STEP — DO NOT RUN without the user's explicit go-ahead. This script
///      only simulates unless called with --broadcast, and it refuses to run on any
///      chain other than 56.
///
///      Run (after user approval):
///        PRIVATE_KEY=<mainnet deployer key>
///        forge script script/DeployMainnet.s.sol --rpc-url https://bsc-dataseed.binance.org --broadcast
///      Then verify source:
///        forge verify-contract --chain-id 56 --verifier sourcify <RADAR_ADDRESS> src/AgentMintRadar.sol:AgentMintRadar
///      And seed the first leads with the curator wallet (cast send ... addLead(...)).
contract DeployMainnet is Script {
    /// @notice Official SPACE ID Agent ID registry on BNB Chain mainnet.
    ///         Verified on-chain 5 Dec 2026: balanceOf(0x9187...16b0) = 1, handleOf = "agit".
    address internal constant AGENT_ID_REGISTRY =
        0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;

    function run() external {
        require(block.chainid == 56, "mainnet only: chain 56 BNB Smart Chain");
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerKey);
        console.log("Deployer:", deployer);
        console.log("Balance (BNB wei):", deployer.balance);
        console.log("Agent ID registry:", AGENT_ID_REGISTRY);

        vm.startBroadcast(deployerKey);
        AgentMintRadar radar = new AgentMintRadar(AGENT_ID_REGISTRY);
        vm.stopBroadcast();

        console.log("AgentMintRadar:", address(radar));
        console.log("Curator:", radar.curator());

        string memory json = string.concat(
            '{"network":"bnb-mainnet","chainId":56,',
            '"agentIdRegistry":"',
            vm.toString(AGENT_ID_REGISTRY),
            '","agentMintRadar":"',
            vm.toString(address(radar)),
            '","curator":"',
            vm.toString(radar.curator()),
            '"}'
        );
        vm.writeFile("deployments/mainnet.json", json);
        console.log("Wrote deployments/mainnet.json");
        console.log("NEXT: verify source on Sourcify, then seed leads via addLead().");
    }
}
