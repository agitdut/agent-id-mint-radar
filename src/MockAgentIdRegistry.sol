// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title MockAgentIdRegistry — TESTNET ONLY
/// @notice Minimal stand-in for the SPACE ID Agent ID registry (mainnet
///         0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F) so AgentMintRadar can be
///         exercised on BSC Testnet (Chapel), where the real registry does not exist.
/// @dev NEVER deploy this to mainnet and NEVER point the mainnet radar at it.
///      Anyone may register any free handle here — it proves the mechanics only,
///      not real Agent ID ownership.
contract MockAgentIdRegistry {
    mapping(address => string) private _handles;
    mapping(bytes32 => address) private _handleOwner;

    event Registered(address indexed wallet, string handle);

    /// @notice Claim a test handle for free. One handle per wallet, one wallet per handle.
    function register(string calldata handle) external {
        require(bytes(handle).length > 0, "empty handle");
        require(bytes(_handles[msg.sender]).length == 0, "already registered");
        bytes32 h = keccak256(bytes(handle));
        require(_handleOwner[h] == address(0), "handle taken");
        _handles[msg.sender] = handle;
        _handleOwner[h] = msg.sender;
        emit Registered(msg.sender, handle);
    }

    /// @notice 1 when the wallet registered a test handle, else 0 (mirrors the real registry).
    function balanceOf(address wallet) external view returns (uint256) {
        return bytes(_handles[wallet]).length > 0 ? 1 : 0;
    }

    /// @notice The wallet's test handle, or "" when unregistered.
    function handleOf(address wallet) external view returns (string memory) {
        return _handles[wallet];
    }
}
