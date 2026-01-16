// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {IReceiveSharesGate, ISendSharesGate, IReceiveAssetsGate, ISendAssetsGate} from "../../src/interfaces/IGate.sol";

contract GateMock is IReceiveSharesGate, ISendSharesGate, IReceiveAssetsGate, ISendAssetsGate {
    bool public canReceiveSharesResult;
    bool public canSendSharesResult;
    bool public canReceiveAssetsResult;
    bool public canSendAssetsResult;

    constructor(bool allow) {
        canReceiveSharesResult = allow;
        canSendSharesResult = allow;
        canReceiveAssetsResult = allow;
        canSendAssetsResult = allow;
    }

    function setAll(bool allow) external {
        canReceiveSharesResult = allow;
        canSendSharesResult = allow;
        canReceiveAssetsResult = allow;
        canSendAssetsResult = allow;
    }

    function canReceiveShares(address) external view returns (bool) {
        return canReceiveSharesResult;
    }

    function canSendShares(address) external view returns (bool) {
        return canSendSharesResult;
    }

    function canReceiveAssets(address) external view returns (bool) {
        return canReceiveAssetsResult;
    }

    function canSendAssets(address) external view returns (bool) {
        return canSendAssetsResult;
    }
}
