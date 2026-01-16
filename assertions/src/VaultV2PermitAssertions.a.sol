// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IERC20} from "../../src/interfaces/IERC20.sol";
import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";
import {IERC2612} from "../../src/interfaces/IERC2612.sol";

contract VaultV2PermitAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertPermitAndApprove.selector, IERC20.approve.selector);
        registerCallTrigger(this.assertPermitAndApprove.selector, IERC2612.permit.selector);
    }

    function assertPermitAndApprove() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertApprove(vault);
        _assertPermit(vault);
    }

    function _assertApprove(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC20.approve.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address spender, uint256 shares) = abi.decode(calls[i].input, (address, uint256));

            ph.forkPostCall(calls[i].id);
            require(vault.allowance(calls[i].caller, spender) == shares, "approve_allowance_mismatch");
        }
    }

    function _assertPermit(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC2612.permit.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address owner, address spender, uint256 shares, uint256 deadline, uint8 v, bytes32 r, bytes32 s) =
                abi.decode(calls[i].input, (address, address, uint256, uint256, uint8, bytes32, bytes32));
            deadline;
            v;
            r;
            s;

            ph.forkPreCall(calls[i].id);
            uint256 preNonce = vault.nonces(owner);

            ph.forkPostCall(calls[i].id);
            uint256 postNonce = vault.nonces(owner);
            require(postNonce == preNonce + 1, "permit_nonce_mismatch");
            require(vault.allowance(owner, spender) == shares, "permit_allowance_mismatch");
        }
    }
}
