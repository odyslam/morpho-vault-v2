// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2OwnerAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertOwnerOnlyCalls.selector, IVaultV2.setOwner.selector);
        registerCallTrigger(this.assertOwnerOnlyCalls.selector, IVaultV2.setCurator.selector);
        registerCallTrigger(this.assertOwnerOnlyCalls.selector, IVaultV2.setIsSentinel.selector);
        registerCallTrigger(this.assertOwnerOnlyCalls.selector, IVaultV2.setName.selector);
        registerCallTrigger(this.assertOwnerOnlyCalls.selector, IVaultV2.setSymbol.selector);
    }

    function assertOwnerOnlyCalls() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertCallerIsOwner(vault, IVaultV2.setOwner.selector);
        _assertCallerIsOwner(vault, IVaultV2.setCurator.selector);
        _assertCallerIsOwner(vault, IVaultV2.setIsSentinel.selector);
        _assertCallerIsOwner(vault, IVaultV2.setName.selector);
        _assertCallerIsOwner(vault, IVaultV2.setSymbol.selector);
    }

    function _assertCallerIsOwner(IVaultV2 vault, bytes4 selector) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), selector);
        for (uint256 i = 0; i < calls.length; i++) {
            ph.forkPreCall(calls[i].id);
            require(calls[i].caller == vault.owner(), "owner_only");
        }
    }
}
