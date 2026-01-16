// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2TimelockQueueAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertTimelockQueue.selector, IVaultV2.submit.selector);
        registerCallTrigger(this.assertTimelockQueue.selector, IVaultV2.revoke.selector);
    }

    function assertTimelockQueue() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertSubmit(vault);
        _assertRevoke(vault);
    }

    function _assertSubmit(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.submit.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            bytes memory data = abi.decode(calls[i].input, (bytes));

            ph.forkPreCall(calls[i].id);
            require(vault.executableAt(data) == 0, "timelock_already_pending");

            ph.forkPostCall(calls[i].id);
            uint256 expectedDelay = _timelockForData(vault, data);
            uint256 executableAt = vault.executableAt(data);
            require(executableAt == block.timestamp + expectedDelay, "timelock_submit_mismatch");
        }
    }

    function _assertRevoke(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.revoke.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            bytes memory data = abi.decode(calls[i].input, (bytes));

            ph.forkPreCall(calls[i].id);
            require(vault.executableAt(data) != 0, "timelock_not_pending");

            ph.forkPostCall(calls[i].id);
            require(vault.executableAt(data) == 0, "timelock_not_revoked");
        }
    }

    function _timelockForData(IVaultV2 vault, bytes memory data) internal view returns (uint256) {
        require(data.length >= 4, "timelock_data_short");
        bytes4 selector = bytes4(data);
        if (selector == IVaultV2.decreaseTimelock.selector) {
            require(data.length >= 8, "timelock_data_short");
            bytes4 targetSelector;
            assembly {
                targetSelector := mload(add(data, 0x24))
            }
            return vault.timelock(targetSelector);
        }
        return vault.timelock(selector);
    }
}
