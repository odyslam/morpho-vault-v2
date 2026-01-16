// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2CuratorAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertCuratorAndSentinelCalls.selector, IVaultV2.submit.selector);
        registerCallTrigger(this.assertCuratorAndSentinelCalls.selector, IVaultV2.revoke.selector);
    }

    function assertCuratorAndSentinelCalls() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertCallerIsCurator(vault, IVaultV2.submit.selector);
        _assertCallerIsCuratorOrSentinel(vault, IVaultV2.revoke.selector);
    }

    function _assertCallerIsCurator(IVaultV2 vault, bytes4 selector) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), selector);
        for (uint256 i = 0; i < calls.length; i++) {
            ph.forkPreCall(calls[i].id);
            require(calls[i].caller == vault.curator(), "curator_only");
        }
    }

    function _assertCallerIsCuratorOrSentinel(IVaultV2 vault, bytes4 selector) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), selector);
        for (uint256 i = 0; i < calls.length; i++) {
            ph.forkPreCall(calls[i].id);
            bool isSentinel = vault.isSentinel(calls[i].caller);
            require(calls[i].caller == vault.curator() || isSentinel, "curator_or_sentinel_only");
        }
    }
}
