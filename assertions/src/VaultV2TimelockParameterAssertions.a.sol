// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2TimelockParameterAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.increaseTimelock.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.decreaseTimelock.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.abdicate.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setPerformanceFee.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setManagementFee.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setPerformanceFeeRecipient.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setManagementFeeRecipient.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.increaseAbsoluteCap.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.increaseRelativeCap.selector);
        registerCallTrigger(this.assertTimelockGuardedCalls.selector, IVaultV2.setForceDeallocatePenalty.selector);
    }

    function assertTimelockGuardedCalls() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertTimelockPre(vault, IVaultV2.increaseTimelock.selector);
        _assertTimelockPre(vault, IVaultV2.decreaseTimelock.selector);
        _assertTimelockPre(vault, IVaultV2.abdicate.selector);
        _assertTimelockPre(vault, IVaultV2.setPerformanceFee.selector);
        _assertTimelockPre(vault, IVaultV2.setManagementFee.selector);
        _assertTimelockPre(vault, IVaultV2.setPerformanceFeeRecipient.selector);
        _assertTimelockPre(vault, IVaultV2.setManagementFeeRecipient.selector);
        _assertTimelockPre(vault, IVaultV2.increaseAbsoluteCap.selector);
        _assertTimelockPre(vault, IVaultV2.increaseRelativeCap.selector);
        _assertTimelockPre(vault, IVaultV2.setForceDeallocatePenalty.selector);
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
