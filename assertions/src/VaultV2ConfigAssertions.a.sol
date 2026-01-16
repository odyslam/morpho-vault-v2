// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IERC20} from "../../src/interfaces/IERC20.sol";
import {IERC4626} from "../../src/interfaces/IERC4626.sol";
import {IAdapterRegistry} from "../../src/interfaces/IAdapterRegistry.sol";
import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";

import "../../src/libraries/ConstantsLib.sol";

contract VaultV2ConfigAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertGateChecks.selector, IERC4626.deposit.selector);
        registerCallTrigger(this.assertGateChecks.selector, IERC4626.mint.selector);
        registerCallTrigger(this.assertGateChecks.selector, IERC4626.withdraw.selector);
        registerCallTrigger(this.assertGateChecks.selector, IERC4626.redeem.selector);
        registerCallTrigger(this.assertGateChecks.selector, IERC20.transfer.selector);
        registerCallTrigger(this.assertGateChecks.selector, IERC20.transferFrom.selector);

        registerCallTrigger(this.assertFeeConfig.selector, IVaultV2.setPerformanceFee.selector);
        registerCallTrigger(this.assertFeeConfig.selector, IVaultV2.setManagementFee.selector);
        registerCallTrigger(this.assertFeeConfig.selector, IVaultV2.setPerformanceFeeRecipient.selector);
        registerCallTrigger(this.assertFeeConfig.selector, IVaultV2.setManagementFeeRecipient.selector);

        registerCallTrigger(this.assertRegistryConfig.selector, IVaultV2.setAdapterRegistry.selector);
        registerCallTrigger(this.assertRegistryConfig.selector, IVaultV2.addAdapter.selector);
    }

    function assertGateChecks() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertDepositGates(vault);
        _assertMintGates(vault);
        _assertWithdrawGates(vault);
        _assertRedeemGates(vault);
        _assertTransferGates(vault);
        _assertTransferFromGates(vault);
    }

    function assertFeeConfig() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        ph.forkPostTx();

        uint256 performanceFee = vault.performanceFee();
        uint256 managementFee = vault.managementFee();

        require(performanceFee <= MAX_PERFORMANCE_FEE, "performance_fee_too_high");
        require(managementFee <= MAX_MANAGEMENT_FEE, "management_fee_too_high");

        if (performanceFee != 0) {
            require(vault.performanceFeeRecipient() != address(0), "missing_performance_recipient");
        }

        if (managementFee != 0) {
            require(vault.managementFeeRecipient() != address(0), "missing_management_recipient");
        }
    }

    function assertRegistryConfig() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        ph.forkPostTx();

        address registry = vault.adapterRegistry();
        if (registry == address(0)) {
            return;
        }

        uint256 adaptersLength = vault.adaptersLength();
        for (uint256 i = 0; i < adaptersLength; i++) {
            address adapter = vault.adapters(i);
            require(IAdapterRegistry(registry).isInRegistry(adapter), "adapter_not_in_registry");
        }
    }

    function _assertDepositGates(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.deposit.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (, address onBehalf) = abi.decode(calls[i].input, (uint256, address));
            ph.forkPreCall(calls[i].id);
            require(vault.canReceiveShares(onBehalf), "gate_receive_shares");
            require(vault.canSendAssets(calls[i].caller), "gate_send_assets");
        }
    }

    function _assertMintGates(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.mint.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (, address onBehalf) = abi.decode(calls[i].input, (uint256, address));
            ph.forkPreCall(calls[i].id);
            require(vault.canReceiveShares(onBehalf), "gate_receive_shares");
            require(vault.canSendAssets(calls[i].caller), "gate_send_assets");
        }
    }

    function _assertWithdrawGates(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.withdraw.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (, address receiver, address onBehalf) =
                abi.decode(calls[i].input, (uint256, address, address));
            ph.forkPreCall(calls[i].id);
            require(vault.canSendShares(onBehalf), "gate_send_shares");
            require(vault.canReceiveAssets(receiver), "gate_receive_assets");
        }
    }

    function _assertRedeemGates(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC4626.redeem.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (, address receiver, address onBehalf) =
                abi.decode(calls[i].input, (uint256, address, address));
            ph.forkPreCall(calls[i].id);
            require(vault.canSendShares(onBehalf), "gate_send_shares");
            require(vault.canReceiveAssets(receiver), "gate_receive_assets");
        }
    }

    function _assertTransferGates(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC20.transfer.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address to,) = abi.decode(calls[i].input, (address, uint256));
            ph.forkPreCall(calls[i].id);
            require(vault.canSendShares(calls[i].caller), "gate_send_shares");
            require(vault.canReceiveShares(to), "gate_receive_shares");
        }
    }

    function _assertTransferFromGates(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IERC20.transferFrom.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address from, address to,) = abi.decode(calls[i].input, (address, address, uint256));
            ph.forkPreCall(calls[i].id);
            require(vault.canSendShares(from), "gate_send_shares");
            require(vault.canReceiveShares(to), "gate_receive_shares");
        }
    }
}
