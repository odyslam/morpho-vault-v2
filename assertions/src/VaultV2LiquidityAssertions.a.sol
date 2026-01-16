// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IERC20} from "../../src/interfaces/IERC20.sol";
import {IERC4626} from "../../src/interfaces/IERC4626.sol";
import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

contract VaultV2LiquidityAssertions is Assertion {
    struct AmountEvent {
        address adapter;
        uint256 assets;
    }

    bytes32 private constant ALLOCATE_SIG = keccak256("Allocate(address,address,uint256,bytes32[],int256)");
    bytes32 private constant DEALLOCATE_SIG = keccak256("Deallocate(address,address,uint256,bytes32[],int256)");

    function triggers() external view override {
        registerCallTrigger(this.assertLiquidityFlows.selector, IERC4626.deposit.selector);
        registerCallTrigger(this.assertLiquidityFlows.selector, IERC4626.mint.selector);
        registerCallTrigger(this.assertLiquidityFlows.selector, IERC4626.withdraw.selector);
        registerCallTrigger(this.assertLiquidityFlows.selector, IERC4626.redeem.selector);
    }

    function assertLiquidityFlows() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        ph.forkPostTx();

        (AmountEvent[] memory allocateEvents, bool[] memory allocateUsed) = _collectEvents(vault, ALLOCATE_SIG);
        (AmountEvent[] memory deallocateEvents, bool[] memory deallocateUsed) = _collectEvents(vault, DEALLOCATE_SIG);

        _assertDepositLiquidity(vault, allocateEvents, allocateUsed);
        _assertMintLiquidity(vault, allocateEvents, allocateUsed);
        _assertWithdrawLiquidity(vault, deallocateEvents, deallocateUsed);
        _assertRedeemLiquidity(vault, deallocateEvents, deallocateUsed);
    }

    function _collectEvents(IVaultV2 vault, bytes32 signature)
        internal
        returns (AmountEvent[] memory events, bool[] memory used)
    {
        PhEvm.Log[] memory logs = ph.getLogs();
        uint256 count;

        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].emitter != address(vault)) {
                continue;
            }
            if (logs[i].topics.length == 0 || logs[i].topics[0] != signature) {
                continue;
            }
            count++;
        }

        events = new AmountEvent[](count);
        used = new bool[](count);

        uint256 index;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].emitter != address(vault)) {
                continue;
            }
            if (logs[i].topics.length == 0 || logs[i].topics[0] != signature) {
                continue;
            }

            address adapter = _topicToAddress(logs[i].topics[2]);
            (uint256 assets,,) = abi.decode(logs[i].data, (uint256, bytes32[], int256));

            events[index] = AmountEvent({adapter: adapter, assets: assets});
            index++;
        }
    }

    function _assertDepositLiquidity(IVaultV2 vault, AmountEvent[] memory events, bool[] memory used) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.deposit.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (uint256 assets,) = abi.decode(calls[i].input, (uint256, address));
            ph.forkPreCall(calls[i].id);
            address liquidityAdapter = vault.liquidityAdapter();
            if (liquidityAdapter == address(0)) {
                continue;
            }
            require(_consumeEvent(events, used, liquidityAdapter, assets), "missing_liquidity_allocate");
        }
    }

    function _assertMintLiquidity(IVaultV2 vault, AmountEvent[] memory events, bool[] memory used) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.mint.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (uint256 shares,) = abi.decode(calls[i].input, (uint256, address));
            ph.forkPreCall(calls[i].id);
            address liquidityAdapter = vault.liquidityAdapter();
            if (liquidityAdapter == address(0)) {
                continue;
            }
            uint256 assets = vault.previewMint(shares);
            require(_consumeEvent(events, used, liquidityAdapter, assets), "missing_liquidity_allocate");
        }
    }

    function _assertWithdrawLiquidity(IVaultV2 vault, AmountEvent[] memory events, bool[] memory used) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.withdraw.selector);
        address asset = vault.asset();
        for (uint256 i = 0; i < calls.length; i++) {
            (uint256 assets,,) = abi.decode(calls[i].input, (uint256, address, address));
            ph.forkPreCall(calls[i].id);
            address liquidityAdapter = vault.liquidityAdapter();
            if (liquidityAdapter == address(0)) {
                continue;
            }
            uint256 idleAssets = IERC20(asset).balanceOf(address(vault));
            if (assets <= idleAssets) {
                continue;
            }
            uint256 deallocateAssets = assets - idleAssets;
            require(_consumeEvent(events, used, liquidityAdapter, deallocateAssets), "missing_liquidity_deallocate");
        }
    }

    function _assertRedeemLiquidity(IVaultV2 vault, AmountEvent[] memory events, bool[] memory used) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.redeem.selector);
        address asset = vault.asset();
        for (uint256 i = 0; i < calls.length; i++) {
            (uint256 shares,,) = abi.decode(calls[i].input, (uint256, address, address));
            ph.forkPreCall(calls[i].id);
            address liquidityAdapter = vault.liquidityAdapter();
            if (liquidityAdapter == address(0)) {
                continue;
            }
            uint256 assets = vault.previewRedeem(shares);
            uint256 idleAssets = IERC20(asset).balanceOf(address(vault));
            if (assets <= idleAssets) {
                continue;
            }
            uint256 deallocateAssets = assets - idleAssets;
            require(_consumeEvent(events, used, liquidityAdapter, deallocateAssets), "missing_liquidity_deallocate");
        }
    }

    function _consumeEvent(AmountEvent[] memory events, bool[] memory used, address adapter, uint256 assets)
        internal
        pure
        returns (bool)
    {
        for (uint256 i = 0; i < events.length; i++) {
            if (used[i]) {
                continue;
            }
            if (events[i].adapter != adapter) {
                continue;
            }
            if (events[i].assets != assets) {
                continue;
            }
            used[i] = true;
            return true;
        }
        return false;
    }

    function _topicToAddress(bytes32 topic) internal pure returns (address) {
        return address(uint160(uint256(topic)));
    }
}
