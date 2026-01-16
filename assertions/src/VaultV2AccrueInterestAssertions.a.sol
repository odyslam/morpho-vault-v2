// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2AccrueInterestAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertAccrueInterestState.selector, IVaultV2.accrueInterest.selector);
    }

    function assertAccrueInterestState() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.accrueInterest.selector);

        for (uint256 i = 0; i < calls.length; i++) {
            ph.forkPreCall(calls[i].id);
            uint256 preFirstTotalAssets = vault.firstTotalAssets();

            ph.forkPostCall(calls[i].id);
            require(vault.lastUpdate() == block.timestamp, "last_update_not_current");

            uint256 postFirstTotalAssets = vault.firstTotalAssets();
            if (preFirstTotalAssets == 0) {
                require(postFirstTotalAssets == vault._totalAssets(), "first_total_assets_not_set");
            } else {
                require(postFirstTotalAssets == preFirstTotalAssets, "first_total_assets_changed");
            }
        }
    }
}
