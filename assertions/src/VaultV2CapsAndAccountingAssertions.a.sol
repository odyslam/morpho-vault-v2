// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IERC20} from "../../src/interfaces/IERC20.sol";
import {IERC4626} from "../../src/interfaces/IERC4626.sol";
import {IAdapter} from "../../src/interfaces/IAdapter.sol";
import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

import {MathLib} from "../../src/libraries/MathLib.sol";
import "../../src/libraries/ConstantsLib.sol";

contract VaultV2CapsAndAccountingAssertions is Assertion {
    using MathLib for uint256;

    bytes32 private constant TRANSFER_SIG = keccak256("Transfer(address,address,uint256)");
    bytes32 private constant ALLOCATE_SIG = keccak256("Allocate(address,address,uint256,bytes32[],int256)");
    bytes32 private constant FORCE_DEALLOCATE_SIG =
        keccak256("ForceDeallocate(address,address,uint256,address,bytes32[],uint256)");

    function triggers() external view override {
        registerCallTrigger(this.assertCapsOnAllocate.selector, IVaultV2.allocate.selector);

        registerCallTrigger(this.assertTotalAssetsConservative.selector, IVaultV2.allocate.selector);
        registerCallTrigger(this.assertTotalAssetsConservative.selector, IVaultV2.deallocate.selector);
        registerCallTrigger(this.assertTotalAssetsConservative.selector, IVaultV2.forceDeallocate.selector);
        registerCallTrigger(this.assertTotalAssetsConservative.selector, IVaultV2.accrueInterest.selector);
        registerCallTrigger(this.assertTotalAssetsConservative.selector, IVaultV2.multicall.selector);
        registerCallTrigger(this.assertTotalAssetsConservative.selector, IERC4626.deposit.selector);
        registerCallTrigger(this.assertTotalAssetsConservative.selector, IERC4626.mint.selector);
        registerCallTrigger(this.assertTotalAssetsConservative.selector, IERC4626.withdraw.selector);
        registerCallTrigger(this.assertTotalAssetsConservative.selector, IERC4626.redeem.selector);

        registerCallTrigger(this.assertMaxRateAccrual.selector, IVaultV2.accrueInterest.selector);

        registerCallTrigger(this.assertSupplyMatchesTransfers.selector, IERC4626.deposit.selector);
        registerCallTrigger(this.assertSupplyMatchesTransfers.selector, IERC4626.mint.selector);
        registerCallTrigger(this.assertSupplyMatchesTransfers.selector, IERC4626.withdraw.selector);
        registerCallTrigger(this.assertSupplyMatchesTransfers.selector, IERC4626.redeem.selector);
        registerCallTrigger(this.assertSupplyMatchesTransfers.selector, IVaultV2.accrueInterest.selector);
        registerCallTrigger(this.assertSupplyMatchesTransfers.selector, IVaultV2.forceDeallocate.selector);

        registerCallTrigger(this.assertForceDeallocatePenalty.selector, IVaultV2.forceDeallocate.selector);
    }

    function assertCapsOnAllocate() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        ph.forkPostTx();

        PhEvm.Log[] memory logs = ph.getLogs();
        uint256 firstTotalAssets = vault.firstTotalAssets();

        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].emitter != address(vault)) {
                continue;
            }
            if (logs[i].topics.length == 0 || logs[i].topics[0] != ALLOCATE_SIG) {
                continue;
            }

            (, bytes32[] memory ids,) = abi.decode(logs[i].data, (uint256, bytes32[], int256));

            for (uint256 j = 0; j < ids.length; j++) {
                uint256 absoluteCap = vault.absoluteCap(ids[j]);
                uint256 relativeCap = vault.relativeCap(ids[j]);
                uint256 allocation = vault.allocation(ids[j]);

                require(absoluteCap > 0, "absolute_cap_zero");
                require(allocation <= absoluteCap, "absolute_cap_exceeded");
                if (relativeCap != WAD && firstTotalAssets != 0) {
                    require(
                        allocation <= firstTotalAssets.mulDivDown(relativeCap, WAD),
                        "relative_cap_exceeded"
                    );
                }
            }
        }
    }

    function assertTotalAssetsConservative() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        ph.forkPostTx();

        uint256 totalAssets = vault._totalAssets();
        uint256 realAssets = IERC20(vault.asset()).balanceOf(address(vault));
        uint256 adaptersLength = vault.adaptersLength();

        for (uint256 i = 0; i < adaptersLength; i++) {
            realAssets += IAdapter(vault.adapters(i)).realAssets();
        }

        require(totalAssets <= realAssets, "total_assets_exceeds_real_assets");
    }

    function assertMaxRateAccrual() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.accrueInterest.selector);

        for (uint256 i = 0; i < calls.length; i++) {
            ph.forkPreCall(calls[i].id);
            uint256 preTotalAssets = vault._totalAssets();
            uint256 preLastUpdate = vault.lastUpdate();
            uint256 maxRate = vault.maxRate();

            uint256 elapsed = block.timestamp - preLastUpdate;
            uint256 maxTotalAssets = preTotalAssets + (preTotalAssets * elapsed).mulDivDown(maxRate, WAD);

            ph.forkPostCall(calls[i].id);
            uint256 postTotalAssets = vault._totalAssets();

            require(postTotalAssets <= maxTotalAssets, "max_rate_exceeded");
        }
    }

    function assertSupplyMatchesTransfers() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        ph.forkPreTx();
        uint256 preSupply = vault.totalSupply();
        ph.forkPostTx();
        uint256 postSupply = vault.totalSupply();

        uint256 minted;
        uint256 burned;

        PhEvm.Log[] memory logs = ph.getLogs();
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].emitter != address(vault)) {
                continue;
            }
            if (logs[i].topics.length == 0 || logs[i].topics[0] != TRANSFER_SIG) {
                continue;
            }

            address from = _topicToAddress(logs[i].topics[1]);
            address to = _topicToAddress(logs[i].topics[2]);
            uint256 amount = abi.decode(logs[i].data, (uint256));

            if (from == address(0)) {
                minted += amount;
            }
            if (to == address(0)) {
                burned += amount;
            }
        }

        uint256 expectedSupply = preSupply + minted;
        require(expectedSupply >= burned, "total_supply_underflow");
        expectedSupply -= burned;

        require(postSupply == expectedSupply, "total_supply_mismatch");
    }

    function assertForceDeallocatePenalty() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        ph.forkPostTx();

        PhEvm.Log[] memory logs = ph.getLogs();
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].emitter != address(vault)) {
                continue;
            }
            if (logs[i].topics.length == 0 || logs[i].topics[0] != FORCE_DEALLOCATE_SIG) {
                continue;
            }

            (address adapter, uint256 assets, bytes32[] memory ids, uint256 penaltyAssets) =
                abi.decode(logs[i].data, (address, uint256, bytes32[], uint256));
            ids;

            uint256 penaltyRate = vault.forceDeallocatePenalty(adapter);
            uint256 expectedPenalty = assets.mulDivUp(penaltyRate, WAD);
            require(penaltyAssets == expectedPenalty, "force_deallocate_penalty_mismatch");
        }
    }

    function _topicToAddress(bytes32 topic) internal pure returns (address) {
        return address(uint160(uint256(topic)));
    }
}
