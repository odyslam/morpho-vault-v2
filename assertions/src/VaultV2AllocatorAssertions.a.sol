// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2AllocatorAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertAllocatorAuthorization.selector, IVaultV2.allocate.selector);
        registerCallTrigger(this.assertAllocatorAuthorization.selector, IVaultV2.deallocate.selector);
        registerCallTrigger(this.assertAllocatorAuthorization.selector, IVaultV2.forceDeallocate.selector);
    }

    function assertAllocatorAuthorization() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertAllocateAuthorized(vault, IVaultV2.allocate.selector);
        _assertDeallocateAuthorized(vault, IVaultV2.deallocate.selector);
        _assertForceDeallocateAuthorized(vault, IVaultV2.forceDeallocate.selector);
    }

    function _assertAllocateAuthorized(IVaultV2 vault, bytes4 selector) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address adapter,,) = abi.decode(calls[i].input, (address, bytes, uint256));
            ph.forkPreCall(calls[i].id);
            require(vault.isAdapter(adapter), "adapter_not_enabled");
            require(vault.isAllocator(calls[i].caller), "allocator_only");
        }
    }

    function _assertDeallocateAuthorized(IVaultV2 vault, bytes4 selector) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address adapter,,) = abi.decode(calls[i].input, (address, bytes, uint256));
            ph.forkPreCall(calls[i].id);
            require(vault.isAdapter(adapter), "adapter_not_enabled");
            bool isAllocator = vault.isAllocator(calls[i].caller);
            bool isSentinel = vault.isSentinel(calls[i].caller);
            require(isAllocator || isSentinel, "allocator_or_sentinel_only");
        }
    }

    function _assertForceDeallocateAuthorized(IVaultV2 vault, bytes4 selector) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address adapter,,,) = abi.decode(calls[i].input, (address, bytes, uint256, address));
            ph.forkPreCall(calls[i].id);
            require(vault.isAdapter(adapter), "adapter_not_enabled");
        }
    }
}
