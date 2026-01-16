// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {CredibleTestWithBacktesting} from "credible-std/CredibleTestWithBacktesting.sol";
import {BacktestingTypes} from "credible-std/utils/BacktestingTypes.sol";

import {VaultV2CapsAndAccountingAssertions} from "../../src/VaultV2CapsAndAccountingAssertions.a.sol";

contract MorphoV2Backtest is CredibleTestWithBacktesting {
    function testBacktest_TotalAssetsConservative() public {
        string memory rpcUrl;
        try vm.envString("MAINNET_RPC_URL") returns (string memory url) {
            rpcUrl = url;
        } catch {
            return;
        }

        BacktestingTypes.BacktestingResults memory results = executeBacktest(
            BacktestingTypes.BacktestingConfig({
                targetContract: 0xb576765fB15505433aF24FEe2c0325895C559FB2,
                endBlock: 24241608,
                blockRange: 500,
                assertionCreationCode: type(VaultV2CapsAndAccountingAssertions).creationCode,
                assertionSelector: VaultV2CapsAndAccountingAssertions.assertTotalAssetsConservative.selector,
                rpcUrl: rpcUrl,
                detailedBlocks: false,
                useTraceFilter: true,
                forkByTxHash: false
            })
        );

        require(results.assertionFailures == 0, "backtest_failures");
    }
}

