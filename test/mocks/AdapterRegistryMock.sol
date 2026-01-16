// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {IAdapterRegistry} from "../../src/interfaces/IAdapterRegistry.sol";

contract AdapterRegistryMock is IAdapterRegistry {
    mapping(address => bool) public registry;

    function setInRegistry(address adapter, bool allowed) external {
        registry[adapter] = allowed;
    }

    function isInRegistry(address account) external view returns (bool) {
        return registry[account];
    }
}
