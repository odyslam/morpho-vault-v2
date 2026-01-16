// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IERC20} from "../../src/interfaces/IERC20.sol";
import {IERC4626} from "../../src/interfaces/IERC4626.sol";
import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2AllowanceAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertAllowanceUpdates.selector, IERC4626.withdraw.selector);
        registerCallTrigger(this.assertAllowanceUpdates.selector, IERC4626.redeem.selector);
        registerCallTrigger(this.assertAllowanceUpdates.selector, IERC20.transferFrom.selector);
    }

    function assertAllowanceUpdates() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertWithdrawAllowance(vault);
        _assertRedeemAllowance(vault);
        _assertTransferFromAllowance(vault);
    }

    function _assertWithdrawAllowance(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.withdraw.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (uint256 assets,, address onBehalf) = abi.decode(calls[i].input, (uint256, address, address));

            ph.forkPreCall(calls[i].id);
            uint256 preAllowance = vault.allowance(onBehalf, calls[i].caller);
            uint256 shares = vault.previewWithdraw(assets);

            ph.forkPostCall(calls[i].id);
            uint256 postAllowance = vault.allowance(onBehalf, calls[i].caller);
            _assertAllowanceDelta(preAllowance, postAllowance, shares, onBehalf, calls[i].caller);
        }
    }

    function _assertRedeemAllowance(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.redeem.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (uint256 shares,, address onBehalf) = abi.decode(calls[i].input, (uint256, address, address));

            ph.forkPreCall(calls[i].id);
            uint256 preAllowance = vault.allowance(onBehalf, calls[i].caller);

            ph.forkPostCall(calls[i].id);
            uint256 postAllowance = vault.allowance(onBehalf, calls[i].caller);
            _assertAllowanceDelta(preAllowance, postAllowance, shares, onBehalf, calls[i].caller);
        }
    }

    function _assertTransferFromAllowance(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC20.transferFrom.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address from,, uint256 shares) = abi.decode(calls[i].input, (address, address, uint256));

            ph.forkPreCall(calls[i].id);
            uint256 preAllowance = vault.allowance(from, calls[i].caller);

            ph.forkPostCall(calls[i].id);
            uint256 postAllowance = vault.allowance(from, calls[i].caller);
            _assertAllowanceDelta(preAllowance, postAllowance, shares, from, calls[i].caller);
        }
    }

    function _assertAllowanceDelta(
        uint256 preAllowance,
        uint256 postAllowance,
        uint256 shares,
        address owner,
        address spender
    ) internal pure {
        if (spender == owner || preAllowance == type(uint256).max) {
            require(postAllowance == preAllowance, "allowance_should_not_change");
            return;
        }
        require(preAllowance >= shares, "allowance_underflow");
        require(postAllowance == preAllowance - shares, "allowance_not_decremented");
    }
}
