// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2TimelockAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setIsAllocator.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setReceiveSharesGate.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setSendSharesGate.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setReceiveAssetsGate.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setSendAssetsGate.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setAdapterRegistry.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.addAdapter.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.removeAdapter.selector);
    }

    function assertTimelockGuardedCalls() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertTimelockPre(vault, IVaultV2.setIsAllocator.selector);
        _assertTimelockPre(vault, IVaultV2.setReceiveSharesGate.selector);
        _assertTimelockPre(vault, IVaultV2.setSendSharesGate.selector);
        _assertTimelockPre(vault, IVaultV2.setReceiveAssetsGate.selector);
        _assertTimelockPre(vault, IVaultV2.setSendAssetsGate.selector);
        _assertTimelockPre(vault, IVaultV2.setAdapterRegistry.selector);
        _assertTimelockPre(vault, IVaultV2.addAdapter.selector);
        _assertTimelockPre(vault, IVaultV2.removeAdapter.selector);
    }

    function _assertTimelockPre(IVaultV2 vault, bytes4 selector) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), selector);
        for (uint256 i = 0; i < calls.length; i++) {
            ph.forkPreCall(calls[i].id);
            bytes memory data = abi.encodePacked(selector, calls[i].input);
            uint256 executableAt = vault.executableAt(data);
            require(executableAt != 0, "timelock_not_submitted");
            require(block.timestamp >= executableAt, "timelock_not_ready");
            require(!vault.abdicated(selector), "timelock_abdicated");

            ph.forkPostCall(calls[i].id);
            require(vault.executableAt(data) == 0, "timelock_not_cleared");
        }
    }
}
