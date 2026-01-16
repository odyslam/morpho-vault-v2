// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.13;

import {CredibleTest} from "credible-std/CredibleTest.sol";
import {stdStorage, StdStorage} from "../../lib/forge-std/src/Test.sol";

import {VaultV2OwnerAssertions} from "../../assertions/src/VaultV2OwnerAssertions.a.sol";
import {VaultV2CuratorAssertions} from "../../assertions/src/VaultV2CuratorAssertions.a.sol";
import {VaultV2TimelockAssertions} from "../../assertions/src/VaultV2TimelockAssertions.a.sol";
import {VaultV2TimelockParameterAssertions} from "../../assertions/src/VaultV2TimelockParameterAssertions.a.sol";
import {VaultV2TimelockQueueAssertions} from "../../assertions/src/VaultV2TimelockQueueAssertions.a.sol";
import {VaultV2AllocatorAssertions} from "../../assertions/src/VaultV2AllocatorAssertions.a.sol";
import {VaultV2AllocatorConfigAssertions} from "../../assertions/src/VaultV2AllocatorConfigAssertions.a.sol";
import {VaultV2CapsAndAccountingAssertions} from "../../assertions/src/VaultV2CapsAndAccountingAssertions.a.sol";
import {VaultV2CapConfigAssertions} from "../../assertions/src/VaultV2CapConfigAssertions.a.sol";
import {VaultV2ConfigAssertions} from "../../assertions/src/VaultV2ConfigAssertions.a.sol";
import {VaultV2LiquidityAssertions} from "../../assertions/src/VaultV2LiquidityAssertions.a.sol";
import {VaultV2AllowanceAssertions} from "../../assertions/src/VaultV2AllowanceAssertions.a.sol";
import {VaultV2PermitAssertions} from "../../assertions/src/VaultV2PermitAssertions.a.sol";
import {VaultV2AccrueInterestAssertions} from "../../assertions/src/VaultV2AccrueInterestAssertions.a.sol";
import {IVaultV2} from "../../src/interfaces/IVaultV2.sol";
import {PERMIT_TYPEHASH} from "../../src/libraries/ConstantsLib.sol";
import "../../src/libraries/ConstantsLib.sol";

import {AdapterMock} from "../../test/mocks/AdapterMock.sol";
import {GateMock} from "../../test/mocks/GateMock.sol";
import {AdapterRegistryMock} from "../../test/mocks/AdapterRegistryMock.sol";
import {BaseTest} from "../../test/BaseTest.sol";

contract VaultV2AssertionsTest is BaseTest, CredibleTest {
    using stdStorage for StdStorage;

    AdapterMock internal adapter;
    GateMock internal gate;
    AdapterRegistryMock internal registry;

    address internal user = makeAddr("user");
    uint256 internal depositAmount = 1000e18;

    function setUp() public override {
        BaseTest.setUp();

        adapter = new AdapterMock(address(vault));
        gate = new GateMock(true);
        registry = new AdapterRegistryMock();

        vm.prank(curator);
        vault.submit(abi.encodeCall(IVaultV2.addAdapter, (address(adapter))));
        vault.addAdapter(address(adapter));

        increaseAbsoluteCap(expectedIdData[0], type(uint128).max);
        increaseAbsoluteCap(expectedIdData[1], type(uint128).max);
        increaseRelativeCap(expectedIdData[0], WAD);
        increaseRelativeCap(expectedIdData[1], WAD);

        deal(address(underlyingToken), user, depositAmount);
        vm.prank(user);
        underlyingToken.approve(address(vault), type(uint256).max);
    }

    function test_assertOwnerOnlyCalls_pass() public {
        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2OwnerAssertions).creationCode,
            fnSelector: VaultV2OwnerAssertions.assertOwnerOnlyCalls.selector
        });

        vm.prank(owner);
        vault.setName("vault");
    }

    function test_assertCuratorAndSentinelCalls_pass() public {
        bytes memory data = abi.encodeCall(IVaultV2.setName, ("vault"));

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CuratorAssertions).creationCode,
            fnSelector: VaultV2CuratorAssertions.assertCuratorAndSentinelCalls.selector
        });

        vm.prank(curator);
        vault.submit(data);
    }

    function test_assertTimelockGuardedCalls_pass() public {
        skip(1);
        bytes memory data = abi.encodeCall(IVaultV2.setReceiveSharesGate, (address(gate)));
        vm.prank(curator);
        vault.submit(data);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2TimelockAssertions).creationCode,
            fnSelector: VaultV2TimelockAssertions.assertTimelockGuardedCalls.selector
        });

        vault.setReceiveSharesGate(address(gate));
    }

    function test_assertTimelockGuardedCalls_params_pass() public {
        skip(1);
        uint256 penaltyRate = 0.01e18;
        bytes memory data = abi.encodeCall(IVaultV2.setForceDeallocatePenalty, (address(adapter), penaltyRate));
        vm.prank(curator);
        vault.submit(data);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2TimelockParameterAssertions).creationCode,
            fnSelector: VaultV2TimelockParameterAssertions.assertTimelockGuardedCalls.selector
        });

        vault.setForceDeallocatePenalty(address(adapter), penaltyRate);
    }

    function test_assertAllocatorAuthorization_pass() public {
        vm.prank(user);
        vault.deposit(depositAmount, user);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2AllocatorAssertions).creationCode,
            fnSelector: VaultV2AllocatorAssertions.assertAllocatorAuthorization.selector
        });

        vm.prank(allocator);
        vault.allocate(address(adapter), hex"", depositAmount / 2);
    }

    function test_assertCapsOnAllocate_pass() public {
        vm.prank(user);
        vault.deposit(depositAmount, user);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapsAndAccountingAssertions).creationCode,
            fnSelector: VaultV2CapsAndAccountingAssertions.assertCapsOnAllocate.selector
        });

        vm.prank(allocator);
        vault.allocate(address(adapter), hex"", depositAmount / 2);
    }

    function test_assertTotalAssetsConservative_pass() public {
        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapsAndAccountingAssertions).creationCode,
            fnSelector: VaultV2CapsAndAccountingAssertions.assertTotalAssetsConservative.selector
        });

        vm.prank(user);
        vault.deposit(depositAmount, user);
    }

    function test_assertTotalAssetsConservative_fail() public {
        writeTotalAssets(depositAmount);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapsAndAccountingAssertions).creationCode,
            fnSelector: VaultV2CapsAndAccountingAssertions.assertTotalAssetsConservative.selector
        });

        bytes[] memory calls = new bytes[](0);

        vm.expectRevert("total_assets_exceeds_real_assets");
        vault.multicall(calls);
    }

    function test_assertMaxRateAccrual_pass() public {
        vm.prank(user);
        vault.deposit(depositAmount, user);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapsAndAccountingAssertions).creationCode,
            fnSelector: VaultV2CapsAndAccountingAssertions.assertMaxRateAccrual.selector
        });

        vault.accrueInterest();
    }

    function test_assertGateChecks_pass() public {
        bytes memory receiveSharesData = abi.encodeCall(IVaultV2.setReceiveSharesGate, (address(gate)));
        bytes memory sendAssetsData = abi.encodeCall(IVaultV2.setSendAssetsGate, (address(gate)));

        vm.prank(curator);
        vault.submit(receiveSharesData);
        vault.setReceiveSharesGate(address(gate));

        vm.prank(curator);
        vault.submit(sendAssetsData);
        vault.setSendAssetsGate(address(gate));

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2ConfigAssertions).creationCode,
            fnSelector: VaultV2ConfigAssertions.assertGateChecks.selector
        });

        vm.prank(user);
        vault.deposit(depositAmount, user);
    }

    function test_assertFeeConfig_pass() public {
        bytes memory recipientData =
            abi.encodeCall(IVaultV2.setPerformanceFeeRecipient, (address(makeAddr("feeRecipient"))));
        vm.prank(curator);
        vault.submit(recipientData);
        vault.setPerformanceFeeRecipient(address(makeAddr("feeRecipient")));

        bytes memory feeData = abi.encodeCall(IVaultV2.setPerformanceFee, (uint256(0.1e18)));
        vm.prank(curator);
        vault.submit(feeData);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2ConfigAssertions).creationCode,
            fnSelector: VaultV2ConfigAssertions.assertFeeConfig.selector
        });

        vault.setPerformanceFee(0.1e18);
    }

    function test_assertFeeConfig_fail() public {
        uint256 performanceFeeSlot = stdstore.target(address(vault)).sig("performanceFee()").find();
        vm.store(address(vault), bytes32(performanceFeeSlot), bytes32(uint256(1)));

        bytes memory feeData = abi.encodeCall(IVaultV2.setManagementFee, (uint256(0)));
        vm.prank(curator);
        vault.submit(feeData);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2ConfigAssertions).creationCode,
            fnSelector: VaultV2ConfigAssertions.assertFeeConfig.selector
        });

        vm.expectRevert("missing_performance_recipient");
        vault.setManagementFee(0);
    }

    function test_assertRegistryConfig_pass() public {
        registry.setInRegistry(address(adapter), true);
        bytes memory data = abi.encodeCall(IVaultV2.setAdapterRegistry, (address(registry)));

        vm.prank(curator);
        vault.submit(data);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2ConfigAssertions).creationCode,
            fnSelector: VaultV2ConfigAssertions.assertRegistryConfig.selector
        });

        vault.setAdapterRegistry(address(registry));
    }

    function test_assertForceDeallocatePenalty_pass() public {
        vm.prank(user);
        vault.deposit(depositAmount, user);

        vm.prank(allocator);
        vault.allocate(address(adapter), hex"", depositAmount / 2);

        uint256 penaltyRate = 0.01e18;
        bytes memory data = abi.encodeCall(IVaultV2.setForceDeallocatePenalty, (address(adapter), penaltyRate));
        vm.prank(curator);
        vault.submit(data);
        vault.setForceDeallocatePenalty(address(adapter), penaltyRate);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapsAndAccountingAssertions).creationCode,
            fnSelector: VaultV2CapsAndAccountingAssertions.assertForceDeallocatePenalty.selector
        });

        vm.prank(user);
        vault.forceDeallocate(address(adapter), hex"", depositAmount / 4, user);
    }

    function test_assertSupplyMatchesTransfers_pass() public {
        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapsAndAccountingAssertions).creationCode,
            fnSelector: VaultV2CapsAndAccountingAssertions.assertSupplyMatchesTransfers.selector
        });

        vm.prank(user);
        vault.deposit(depositAmount, user);
    }

    function test_assertLiquidityFlows_pass_deposit() public {
        vm.prank(allocator);
        vault.setLiquidityAdapterAndData(address(adapter), hex"");

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2LiquidityAssertions).creationCode,
            fnSelector: VaultV2LiquidityAssertions.assertLiquidityFlows.selector
        });

        vm.prank(user);
        vault.deposit(depositAmount, user);
    }

    function test_assertLiquidityFlows_pass_withdraw() public {
        vm.prank(allocator);
        vault.setLiquidityAdapterAndData(address(adapter), hex"");

        vm.prank(user);
        vault.deposit(depositAmount, user);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2LiquidityAssertions).creationCode,
            fnSelector: VaultV2LiquidityAssertions.assertLiquidityFlows.selector
        });

        vm.prank(user);
        vault.withdraw(depositAmount / 2, user, user);
    }

    function test_assertTimelockQueue_submit_pass() public {
        bytes memory data = abi.encodeCall(IVaultV2.setSendAssetsGate, (address(gate)));

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2TimelockQueueAssertions).creationCode,
            fnSelector: VaultV2TimelockQueueAssertions.assertTimelockQueue.selector
        });

        vm.prank(curator);
        vault.submit(data);
    }

    function test_assertTimelockQueue_revoke_pass() public {
        bytes memory data = abi.encodeCall(IVaultV2.setSendAssetsGate, (address(gate)));
        vm.prank(curator);
        vault.submit(data);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2TimelockQueueAssertions).creationCode,
            fnSelector: VaultV2TimelockQueueAssertions.assertTimelockQueue.selector
        });

        vm.prank(curator);
        vault.revoke(data);
    }

    function test_assertCapConfig_increaseAbsolute_pass() public {
        bytes memory idData = "id-2";
        uint256 newCap = 2_000e18;
        bytes memory data = abi.encodeCall(IVaultV2.increaseAbsoluteCap, (idData, newCap));
        vm.prank(curator);
        vault.submit(data);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapConfigAssertions).creationCode,
            fnSelector: VaultV2CapConfigAssertions.assertCapConfig.selector
        });

        vault.increaseAbsoluteCap(idData, newCap);
    }

    function test_assertCapConfig_decreaseAbsolute_pass() public {
        bytes memory idData = "id-3";
        increaseAbsoluteCap(idData, 2_000e18);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapConfigAssertions).creationCode,
            fnSelector: VaultV2CapConfigAssertions.assertCapConfig.selector
        });

        vm.prank(curator);
        vault.decreaseAbsoluteCap(idData, 1_000e18);
    }

    function test_assertCapConfig_increaseRelative_pass() public {
        bytes memory idData = "id-2";
        uint256 newCap = 0.5e18;
        bytes memory data = abi.encodeCall(IVaultV2.increaseRelativeCap, (idData, newCap));
        vm.prank(curator);
        vault.submit(data);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapConfigAssertions).creationCode,
            fnSelector: VaultV2CapConfigAssertions.assertCapConfig.selector
        });

        vault.increaseRelativeCap(idData, newCap);
    }

    function test_assertCapConfig_decreaseRelative_pass() public {
        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2CapConfigAssertions).creationCode,
            fnSelector: VaultV2CapConfigAssertions.assertCapConfig.selector
        });

        vm.prank(curator);
        vault.decreaseRelativeCap(expectedIdData[0], 0.5e18);
    }

    function test_assertAllocatorConfig_setMaxRate_pass() public {
        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2AllocatorConfigAssertions).creationCode,
            fnSelector: VaultV2AllocatorConfigAssertions.assertAllocatorConfig.selector
        });

        vm.prank(allocator);
        vault.setMaxRate(MAX_MAX_RATE / 2);
    }

    function test_assertAllocatorConfig_setLiquidityAdapter_pass() public {
        bytes memory newData = hex"1234";

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2AllocatorConfigAssertions).creationCode,
            fnSelector: VaultV2AllocatorConfigAssertions.assertAllocatorConfig.selector
        });

        vm.prank(allocator);
        vault.setLiquidityAdapterAndData(address(adapter), newData);
    }

    function test_assertAllowanceUpdates_withdraw_pass() public {
        address spender = makeAddr("spender");
        vm.prank(user);
        vault.deposit(depositAmount, user);

        uint256 assets = depositAmount / 4;
        uint256 shares = vault.previewWithdraw(assets);
        vm.prank(user);
        vault.approve(spender, shares);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2AllowanceAssertions).creationCode,
            fnSelector: VaultV2AllowanceAssertions.assertAllowanceUpdates.selector
        });

        vm.prank(spender);
        vault.withdraw(assets, user, user);
    }

    function test_assertAllowanceUpdates_redeem_pass() public {
        address spender = makeAddr("spender");
        vm.prank(user);
        vault.deposit(depositAmount, user);

        uint256 shares = vault.balanceOf(user) / 4;
        vm.prank(user);
        vault.approve(spender, shares);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2AllowanceAssertions).creationCode,
            fnSelector: VaultV2AllowanceAssertions.assertAllowanceUpdates.selector
        });

        vm.prank(spender);
        vault.redeem(shares, user, user);
    }

    function test_assertAllowanceUpdates_transferFrom_pass() public {
        address spender = makeAddr("spender");
        vm.prank(user);
        vault.deposit(depositAmount, user);

        uint256 shares = vault.balanceOf(user) / 4;
        vm.prank(user);
        vault.approve(spender, shares);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2AllowanceAssertions).creationCode,
            fnSelector: VaultV2AllowanceAssertions.assertAllowanceUpdates.selector
        });

        vm.prank(spender);
        vault.transferFrom(user, spender, shares);
    }

    function test_assertPermitAndApprove_approve_pass() public {
        address spender = makeAddr("spender");

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2PermitAssertions).creationCode,
            fnSelector: VaultV2PermitAssertions.assertPermitAndApprove.selector
        });

        vm.prank(user);
        vault.approve(spender, 123);
    }

    function test_assertPermitAndApprove_permit_pass() public {
        uint256 privateKey = 0xA11CE;
        address ownerAddress = vm.addr(privateKey);
        address spender = makeAddr("spender");
        uint256 shares = 456;
        uint256 nonce = vault.nonces(ownerAddress);
        uint256 deadline = block.timestamp + 1 days;

        (uint8 v, bytes32 r, bytes32 s) =
            _signPermit(privateKey, ownerAddress, spender, shares, nonce, deadline);

        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2PermitAssertions).creationCode,
            fnSelector: VaultV2PermitAssertions.assertPermitAndApprove.selector
        });

        vault.permit(ownerAddress, spender, shares, deadline, v, r, s);
    }

    function test_assertAccrueInterestState_pass() public {
        cl.assertion({
            adopter: address(vault),
            createData: type(VaultV2AccrueInterestAssertions).creationCode,
            fnSelector: VaultV2AccrueInterestAssertions.assertAccrueInterestState.selector
        });

        vault.accrueInterest();
    }

    function _signPermit(
        uint256 privateKey,
        address ownerAddress,
        address spender,
        uint256 shares,
        uint256 nonce,
        uint256 deadline
    ) internal view returns (uint8, bytes32, bytes32) {
        bytes32 hashStruct = keccak256(abi.encode(PERMIT_TYPEHASH, ownerAddress, spender, shares, nonce, deadline));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", vault.DOMAIN_SEPARATOR(), hashStruct));
        return vm.sign(privateKey, digest);
    }
}
