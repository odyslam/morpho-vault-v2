// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {Assertion} from "credible-std/Assertion.sol";
import {PhEvm} from "credible-std/PhEvm.sol";

import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";
import "../../src/libraries/ConstantsLib.sol";

contract VaultV2AllocatorConfigAssertions is Assertion {
    function triggers() external view override {
        registerCallTrigger(this.assertAllocatorConfig.selector, IVaultV2.setMaxRate.selector);
        registerCallTrigger(this.assertAllocatorConfig.selector, IVaultV2.setLiquidityAdapterAndData.selector);
    }

    function assertAllocatorConfig() external {
        IVaultV2 vault = IVaultV2(ph.getAssertionAdopter());
        _assertSetMaxRate(vault);
        _assertSetLiquidityAdapter(vault);
    }

    function _assertSetMaxRate(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls = ph.getAllCallInputs(address(vault), IVaultV2.setMaxRate.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            uint256 newMaxRate = abi.decode(calls[i].input, (uint256));

            ph.forkPreCall(calls[i].id);
            require(vault.isAllocator(calls[i].caller), "allocator_only");

            ph.forkPostCall(calls[i].id);
            require(newMaxRate <= MAX_MAX_RATE, "max_rate_too_high");
            require(vault.maxRate() == newMaxRate, "max_rate_mismatch");
        }
    }

    function _assertSetLiquidityAdapter(IVaultV2 vault) internal {
        PhEvm.CallInputs[] memory calls =
            ph.getAllCallInputs(address(vault), IVaultV2.setLiquidityAdapterAndData.selector);
        for (uint256 i = 0; i < calls.length; i++) {
            (address newAdapter, bytes memory newData) = abi.decode(calls[i].input, (address, bytes));

            ph.forkPreCall(calls[i].id);
            require(vault.isAllocator(calls[i].caller), "allocator_only");

            ph.forkPostCall(calls[i].id);
            require(vault.liquidityAdapter() == newAdapter, "liquidity_adapter_mismatch");
            require(
                keccak256(vault.liquidityData()) == keccak256(newData),
                "liquidity_data_mismatch"
            );
        }
    }
}
