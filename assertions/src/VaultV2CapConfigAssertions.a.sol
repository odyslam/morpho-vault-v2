// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";
import "../../src/libraries/ConstantsLib.sol";

contract VaultV2CapConfigAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertCapConfig.selector, IVaultV2.increaseAbsoluteCap.selector);
        registerCallTrigger(this.assertCapConfig.selector, IVaultV2.decreaseAbsoluteCap.selector);
        registerCallTrigger(this.assertCapConfig.selector, IVaultV2.increaseRelativeCap.selector);
        registerCallTrigger(this.assertCapConfig.selector, IVaultV2.decreaseRelativeCap.selector);
    }

    function assertCapConfig() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertIncreaseAbsoluteCap(vault);
        _assertDecreaseAbsoluteCap(vault);
        _assertIncreaseRelativeCap(vault);
        _assertDecreaseRelativeCap(vault);
    }

    function _assertIncreaseAbsoluteCap(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.increaseAbsoluteCap.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (bytes memory idData, uint256 newCap) = abi.decode(calls[i].input, (bytes, uint256));
            bytes32 id = keccak256(idData);

            ph.forkPreCall(calls[i].id);
            uint256 preCap = vault.absoluteCap(id);

            ph.forkPostCall(calls[i].id);
            uint256 postCap = vault.absoluteCap(id);
            require(newCap >= preCap, "absolute_cap_not_increasing");
            require(postCap == newCap, "absolute_cap_mismatch");
        }
    }

    function _assertDecreaseAbsoluteCap(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.decreaseAbsoluteCap.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (bytes memory idData, uint256 newCap) = abi.decode(calls[i].input, (bytes, uint256));
            bytes32 id = keccak256(idData);

            ph.forkPreCall(calls[i].id);
            uint256 preCap = vault.absoluteCap(id);
            bool isSentinel = vault.isSentinel(calls[i].caller);
            require(calls[i].caller == vault.curator() || isSentinel, "curator_or_sentinel_only");

            ph.forkPostCall(calls[i].id);
            uint256 postCap = vault.absoluteCap(id);
            require(newCap <= preCap, "absolute_cap_not_decreasing");
            require(postCap == newCap, "absolute_cap_mismatch");
        }
    }

    function _assertIncreaseRelativeCap(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.increaseRelativeCap.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (bytes memory idData, uint256 newCap) = abi.decode(calls[i].input, (bytes, uint256));
            bytes32 id = keccak256(idData);

            ph.forkPreCall(calls[i].id);
            uint256 preCap = vault.relativeCap(id);

            ph.forkPostCall(calls[i].id);
            uint256 postCap = vault.relativeCap(id);
            require(newCap <= WAD, "relative_cap_above_one");
            require(newCap >= preCap, "relative_cap_not_increasing");
            require(postCap == newCap, "relative_cap_mismatch");
        }
    }

    function _assertDecreaseRelativeCap(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.decreaseRelativeCap.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (bytes memory idData, uint256 newCap) = abi.decode(calls[i].input, (bytes, uint256));
            bytes32 id = keccak256(idData);

            ph.forkPreCall(calls[i].id);
            uint256 preCap = vault.relativeCap(id);
            bool isSentinel = vault.isSentinel(calls[i].caller);
            require(calls[i].caller == vault.curator() || isSentinel, "curator_or_sentinel_only");

            ph.forkPostCall(calls[i].id);
            uint256 postCap = vault.relativeCap(id);
            require(newCap <= preCap, "relative_cap_not_decreasing");
            require(postCap == newCap, "relative_cap_mismatch");
            require(postCap <= WAD, "relative_cap_above_one");
        }
    }
}
