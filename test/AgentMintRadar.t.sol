// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {AgentMintRadar} from "../src/AgentMintRadar.sol";
import {MockAgentIdRegistry} from "../src/MockAgentIdRegistry.sol";

contract AgentMintRadarTest is Test {
    AgentMintRadar internal radar;
    MockAgentIdRegistry internal registry;

    address internal curator = address(0xC0FFEE);
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    event CheckIn(
        address indexed agent,
        bytes32 indexed agentIdHash,
        uint256 indexed day,
        uint256 streak,
        uint256 totalCheckIns
    );

    function setUp() public {
        vm.startPrank(curator);
        registry = new MockAgentIdRegistry();
        radar = new AgentMintRadar(address(registry));
        vm.stopPrank();

        // Alice and Bob hold (mock) Agent IDs; curator does not.
        vm.prank(alice);
        registry.register("alice");
        vm.prank(bob);
        registry.register("bob");
    }

    // ------------------------------------------------------------------------
    // Check-in
    // ------------------------------------------------------------------------
    function test_CheckIn_RevertsWithoutAgentId() public {
        vm.prank(curator); // curator holds no Agent ID
        vm.expectRevert(AgentMintRadar.NotAgentIdHolder.selector);
        radar.checkIn();
    }

    function test_CheckIn_SucceedsAndRecords() public {
        vm.expectEmit(true, true, true, true, address(radar));
        emit CheckIn(alice, keccak256("alice"), block.timestamp / 1 days + 1, 1, 1);

        vm.prank(alice);
        radar.checkIn();

        (uint256 count, uint256 currentStreak, uint256 lastDay, bytes32 handleHash) =
            radar.checkInStats(alice);
        assertEq(count, 1);
        assertEq(currentStreak, 1);
        assertEq(lastDay, block.timestamp / 1 days + 1);
        assertEq(handleHash, keccak256("alice"));
        assertEq(radar.totalCheckIns(), 1);
        assertEq(radar.uniqueAgents(), 1);
        assertEq(radar.scoutLevel(alice), 1); // Scout
    }

    function test_CheckIn_TwiceSameDayReverts() public {
        vm.prank(alice);
        radar.checkIn();
        vm.prank(alice);
        vm.expectRevert(AgentMintRadar.AlreadyCheckedInToday.selector);
        radar.checkIn();
    }

    function test_CheckIn_NextDayStreakGrows() public {
        vm.prank(alice);
        radar.checkIn();
        vm.warp(block.timestamp + 1 days);
        vm.prank(alice);
        radar.checkIn();
        (, uint256 currentStreak,,) = radar.checkInStats(alice);
        assertEq(currentStreak, 2);
        assertEq(radar.scoutLevel(alice), 1);
    }

    function test_CheckIn_SkippedDayResetsStreak() public {
        vm.prank(alice);
        radar.checkIn();
        vm.warp(block.timestamp + 1 days);
        vm.prank(alice);
        radar.checkIn();
        vm.warp(block.timestamp + 2 days); // skip one day
        vm.prank(alice);
        radar.checkIn();
        (, uint256 currentStreak,,) = radar.checkInStats(alice);
        assertEq(currentStreak, 1);
    }

    function test_CheckIn_UniqueAgentsCountsDistinctWallets() public {
        vm.prank(alice);
        radar.checkIn();
        vm.prank(bob);
        radar.checkIn();
        assertEq(radar.uniqueAgents(), 2);
        assertEq(radar.totalCheckIns(), 2);
    }

    function test_CheckIn_RegistryUnreachableFailsClosed() public {
        // Point a radar at an EOA (no code): balanceOf returns nothing -> RegistryCallFailed.
        vm.prank(curator);
        AgentMintRadar broken = new AgentMintRadar(address(0x1234));
        vm.prank(alice);
        vm.expectRevert(AgentMintRadar.RegistryCallFailed.selector);
        broken.checkIn();
    }

    function test_ScoutLevelThresholds() public {
        assertEq(radar.scoutLevel(alice), 0);
        for (uint256 i; i < 14; i++) {
            vm.prank(alice);
            radar.checkIn();
            vm.warp(block.timestamp + 1 days);
        }
        assertEq(radar.checkInCount(alice), 14);
        assertEq(radar.scoutLevel(alice), 4); // Radar Master
    }

    // ------------------------------------------------------------------------
    // Leads
    // ------------------------------------------------------------------------
    function test_AddLead_OnlyCurator() public {
        vm.prank(alice);
        vm.expectRevert(AgentMintRadar.NotCurator.selector);
        radar.addLead("DinoAgent Eggs", address(0x7dF7), "claimFree()");
    }

    function test_AddLead_SucceedsAndLists() public {
        vm.prank(curator);
        uint256 id = radar.addLead(
            "DinoAgent Eggs", 0x7dF7fD03bD5b7a024B1341849AaD14758f12a4A8, "claimFree()"
        );
        assertEq(id, 0);
        assertEq(radar.leadCount(), 1);
        assertTrue(radar.isLeadTarget(0x7dF7fD03bD5b7a024B1341849AaD14758f12a4A8));

        AgentMintRadar.Lead memory lead = radar.getLead(0);
        assertEq(lead.name, "DinoAgent Eggs");
        assertEq(lead.target, 0x7dF7fD03bD5b7a024B1341849AaD14758f12a4A8);
        assertEq(lead.mintFn, "claimFree()");
        assertTrue(lead.active);

        AgentMintRadar.Lead[] memory active = radar.getActiveLeads();
        assertEq(active.length, 1);
    }

    function test_AddLead_RejectsDuplicateTargetAndBadInput() public {
        vm.startPrank(curator);
        radar.addLead("DinoAgent Eggs", 0x7dF7fD03bD5b7a024B1341849AaD14758f12a4A8, "claimFree()");
        vm.expectRevert(AgentMintRadar.InvalidLead.selector);
        radar.addLead("Same target again", 0x7dF7fD03bD5b7a024B1341849AaD14758f12a4A8, "claimFree()");
        vm.expectRevert(AgentMintRadar.InvalidLead.selector);
        radar.addLead("Zero target", address(0), "claimFree()");
        vm.expectRevert(AgentMintRadar.InvalidLead.selector);
        radar.addLead("", address(0xBEEF), "claimFree()");
        vm.stopPrank();
    }

    function test_DeactivateLead() public {
        vm.prank(curator);
        radar.addLead("DinoAgent Eggs", 0x7dF7fD03bD5b7a024B1341849AaD14758f12a4A8, "claimFree()");
        vm.prank(alice);
        vm.expectRevert(AgentMintRadar.NotCurator.selector);
        radar.deactivateLead(0);
        vm.prank(curator);
        radar.deactivateLead(0);
        assertFalse(radar.getLead(0).active);
        assertFalse(radar.isLeadTarget(0x7dF7fD03bD5b7a024B1341849AaD14758f12a4A8));
        assertEq(radar.getActiveLeads().length, 0);
        vm.prank(curator);
        vm.expectRevert(AgentMintRadar.LeadNotActive.selector);
        radar.deactivateLead(0);
    }

    function test_TransferCurator() public {
        vm.prank(alice);
        vm.expectRevert(AgentMintRadar.NotCurator.selector);
        radar.transferCurator(alice);
        vm.prank(curator);
        radar.transferCurator(alice);
        assertEq(radar.curator(), alice);
        vm.prank(curator);
        vm.expectRevert(AgentMintRadar.NotCurator.selector);
        radar.addLead("No longer curator", address(0xBEEF), "mint()");
        vm.prank(alice);
        radar.addLead("New curator works", address(0xBEEF), "mint()");
        assertEq(radar.leadCount(), 1);
    }

    // ------------------------------------------------------------------------
    // No funds, no tokens
    // ------------------------------------------------------------------------
    function test_ContractCannotReceiveBNB() public {
        vm.deal(address(this), 1 ether);
        (bool ok,) = address(radar).call{value: 1 ether}("");
        assertFalse(ok);
        assertEq(address(radar).balance, 0);
    }

    function test_Views() public {
        assertTrue(radar.holdsAgentId(alice));
        assertFalse(radar.holdsAgentId(curator));
        assertEq(radar.agentHandle(alice), "alice");
        assertEq(radar.agentHandle(curator), "");
    }
}
