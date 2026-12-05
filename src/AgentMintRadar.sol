// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title AgentMintRadar — Agent ID-gated free-mint radar registry
/// @author agitdut — built for the Binance Agent ID Hackathon (Innovation Award)
/// @notice A registry where Agent ID holders check in for free (gas-only) once a day,
///         and a curator publishes verified free-mint leads (price-0 mints on BNB Chain).
///
///         Security / compliance notes:
///         - This contract distributes NO tokens and holds NO funds: it has no payable
///           functions, no receive/fallback, no withdraw, no selfdestruct, no upgrade.
///         - The only privileged role is `curator`, who can add/deactivate leads and
///           transfer curatorship. The curator CANNOT touch user check-ins, mint anything,
///           or move funds (there are none).
///         - Agent ID ownership is verified against the official SPACE ID Agent ID
///           registry (0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F on BNB Chain mainnet):
///           `balanceOf(wallet) > 0` means the wallet holds an Agent ID. Calls are
///           wrapped in try/catch so a registry outage fails closed, not open.
///         - The "badge" (Scout level) is a pure on-chain reputation record derived from
///           check-in count. It is NOT a token — nothing is minted or transferred to users,
///           in line with the hackathon rule against distributing tokens to users.

/// @dev Minimal interface of the SPACE ID Agent ID registry (see DinoAgent /
///      ForgeMinersV2, both verified on Sourcify against this registry).
interface IAgentId {
    function balanceOf(address wallet) external view returns (uint256);
    function handleOf(address wallet) external view returns (string memory);
}

contract AgentMintRadar {
    // ------------------------------------------------------------------------
    // Errors
    // ------------------------------------------------------------------------
    error NotAgentIdHolder();
    error AlreadyCheckedInToday();
    error NotCurator();
    error InvalidLead();
    error InvalidCurator();
    error RegistryCallFailed();
    error LeadNotActive();

    // ------------------------------------------------------------------------
    // Types
    // ------------------------------------------------------------------------
    /// @notice A curated, verified free-mint lead. `target` is the mint contract,
    ///         `mintFn` is the exact price-0 function to call (e.g. "claimFree()").
    struct Lead {
        string name;
        address target;
        string mintFn;
        uint64 addedAt;
        bool active;
    }

    // ------------------------------------------------------------------------
    // State
    // ------------------------------------------------------------------------
    /// @notice Official SPACE ID Agent ID registry (mainnet) or a test mock.
    IAgentId public immutable agentIdRegistry;

    /// @notice Only role: publishes / deactivates leads. Cannot touch funds or check-ins.
    address public curator;

    /// @notice Total check-ins ever recorded.
    uint256 public totalCheckIns;
    /// @notice Number of distinct wallets that have checked in at least once.
    uint256 public uniqueAgents;

    mapping(address => uint256) public checkInCount;
    mapping(address => uint256) public lastCheckInDay;
    mapping(address => uint256) public streak;
    /// @notice keccak256 of the caller's Agent ID handle (0 if the registry did not answer).
    mapping(address => bytes32) public agentIdHash;

    Lead[] private _leads;
    /// @notice True while a lead for this target contract is active (one active lead per target).
    mapping(address => bool) public isLeadTarget;

    // ------------------------------------------------------------------------
    // Events — the CheckIn event is the auditable proof of "N Agent ID addresses
    // interacted with the contract" for the hackathon's 30-address threshold.
    // ------------------------------------------------------------------------
    event CheckIn(
        address indexed agent,
        bytes32 indexed agentIdHash,
        uint256 indexed day,
        uint256 streak,
        uint256 totalCheckIns
    );
    event LeadAdded(uint256 indexed leadId, string name, address indexed target, string mintFn);
    event LeadDeactivated(uint256 indexed leadId);
    event CuratorTransferred(address indexed oldCurator, address indexed newCurator);

    // ------------------------------------------------------------------------
    // Constructor
    // ------------------------------------------------------------------------
    constructor(address _agentIdRegistry) {
        require(_agentIdRegistry != address(0), "registry zero");
        agentIdRegistry = IAgentId(_agentIdRegistry);
        curator = msg.sender;
    }

    // ------------------------------------------------------------------------
    // Check-in (free, gas-only)
    // ------------------------------------------------------------------------
    /// @notice Check in once per day. Caller must hold an Agent ID.
    /// @dev Day = UTC day number, 1-based (day 0 is reserved for "never checked in").
    ///      Streak counts consecutive UTC days.
    function checkIn() external {
        uint256 day = block.timestamp / 1 days + 1;
        if (lastCheckInDay[msg.sender] == day) revert AlreadyCheckedInToday();

        // Fail closed if the registry has no code (wrong address / not deployed
        // on this chain) or is unreachable. The extcodesize check must come
        // first: a high-level call to a code-less address returns empty data,
        // and ABI-decoding that empty return reverts OUTSIDE the try/catch.
        if (address(agentIdRegistry).code.length == 0) revert RegistryCallFailed();

        // Fail closed if the registry call itself reverts.
        uint256 balance;
        try agentIdRegistry.balanceOf(msg.sender) returns (uint256 b) {
            balance = b;
        } catch {
            revert RegistryCallFailed();
        }
        if (balance == 0) revert NotAgentIdHolder();

        // Best-effort handle record; a silent handleOf must not block check-in.
        try agentIdRegistry.handleOf(msg.sender) returns (string memory h) {
            if (bytes(h).length > 0) {
                agentIdHash[msg.sender] = keccak256(bytes(h));
            }
        } catch {}

        if (lastCheckInDay[msg.sender] == day - 1) {
            streak[msg.sender] += 1;
        } else {
            streak[msg.sender] = 1;
        }
        lastCheckInDay[msg.sender] = day;

        if (checkInCount[msg.sender] == 0) {
            uniqueAgents += 1;
        }
        checkInCount[msg.sender] += 1;
        totalCheckIns += 1;

        emit CheckIn(
            msg.sender,
            agentIdHash[msg.sender],
            day,
            streak[msg.sender],
            totalCheckIns
        );
    }

    // ------------------------------------------------------------------------
    // Leads (curator only)
    // ------------------------------------------------------------------------
    /// @notice Publish a verified free-mint lead. One active lead per target contract.
    function addLead(string calldata name, address target, string calldata mintFn)
        external
        returns (uint256 leadId)
    {
        if (msg.sender != curator) revert NotCurator();
        if (target == address(0) || isLeadTarget[target]) revert InvalidLead();
        if (bytes(name).length == 0 || bytes(mintFn).length == 0) revert InvalidLead();

        leadId = _leads.length;
        _leads.push(
            Lead({
                name: name,
                target: target,
                mintFn: mintFn,
                addedAt: uint64(block.timestamp),
                active: true
            })
        );
        isLeadTarget[target] = true;
        emit LeadAdded(leadId, name, target, mintFn);
    }

    /// @notice Deactivate a lead (e.g. quota exhausted, mint closed, or re-audit failed).
    function deactivateLead(uint256 leadId) external {
        if (msg.sender != curator) revert NotCurator();
        if (leadId >= _leads.length || !_leads[leadId].active) revert LeadNotActive();
        _leads[leadId].active = false;
        isLeadTarget[_leads[leadId].target] = false;
        emit LeadDeactivated(leadId);
    }

    /// @notice Hand curatorship to another address. No other privilege exists.
    function transferCurator(address newCurator) external {
        if (msg.sender != curator) revert NotCurator();
        if (newCurator == address(0) || newCurator == curator) revert InvalidCurator();
        address oldCurator = curator;
        curator = newCurator;
        emit CuratorTransferred(oldCurator, newCurator);
    }

    // ------------------------------------------------------------------------
    // Views
    // ------------------------------------------------------------------------
    /// @notice True when the wallet holds at least one Agent ID (registry unreachable = false).
    function holdsAgentId(address wallet) external view returns (bool) {
        if (address(agentIdRegistry).code.length == 0) return false;
        try agentIdRegistry.balanceOf(wallet) returns (uint256 b) {
            return b > 0;
        } catch {
            return false;
        }
    }

    /// @notice The wallet's Agent ID handle, or "" when the registry does not answer.
    function agentHandle(address wallet) external view returns (string memory) {
        if (address(agentIdRegistry).code.length == 0) return "";
        try agentIdRegistry.handleOf(wallet) returns (string memory h) {
            return h;
        } catch {
            return "";
        }
    }

    /// @notice (checkInCount, streak, lastCheckInDay, agentIdHash) for a wallet.
    function checkInStats(address wallet)
        external
        view
        returns (uint256 count, uint256 currentStreak, uint256 lastDay, bytes32 handleHash)
    {
        return (
            checkInCount[wallet],
            streak[wallet],
            lastCheckInDay[wallet],
            agentIdHash[wallet]
        );
    }

    /// @notice Scout level from lifetime check-ins. Pure view, not a token.
    ///         0 = none, 1 = Scout (>=1), 2 = Ranger (>=3), 3 = Pathfinder (>=7), 4 = Radar Master (>=14).
    function scoutLevel(address wallet) external view returns (uint256) {
        uint256 n = checkInCount[wallet];
        if (n >= 14) return 4;
        if (n >= 7) return 3;
        if (n >= 3) return 2;
        if (n >= 1) return 1;
        return 0;
    }

    /// @notice Number of leads ever added (including deactivated ones).
    function leadCount() external view returns (uint256) {
        return _leads.length;
    }

    /// @notice Full lead record by id.
    function getLead(uint256 leadId) external view returns (Lead memory) {
        require(leadId < _leads.length, "lead out of range");
        return _leads[leadId];
    }

    /// @notice All currently active leads.
    function getActiveLeads() external view returns (Lead[] memory) {
        uint256 activeCount;
        for (uint256 i; i < _leads.length; i++) {
            if (_leads[i].active) activeCount++;
        }
        Lead[] memory out = new Lead[](activeCount);
        uint256 j;
        for (uint256 i; i < _leads.length; i++) {
            if (_leads[i].active) {
                out[j] = _leads[i];
                j++;
            }
        }
        return out;
    }
}
