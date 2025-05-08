// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.25;

import {GhostMessenger} from "@ghostMessenger/GhostMessenger.sol";
import {GasRouter} from "@hyperlane-xyz/client/GasRouter.sol";
import {BaseMessenger} from "./BaseMessenger.sol";
import { TypeCasts } from "../libs/TypeCasts.sol";
import {Router7683Message} from "../libs/Route7683Message.sol";
import {GhostGateway} from "../GhostGateway.sol";

contract GMAdapter is BaseMessenger, GhostMessenger {
    // mapping (uint256 chainId => address dstAdapter) dstAdapters;
    // error NoDstAdapter();
    constructor(
        address _hub7683,
        address _relayer,
        address _owner,
        address _feeValidator
    ) BaseMessenger(_hub7683) GhostMessenger(_relayer, _owner, _feeValidator) {}

    function _handleMessengerSettlement(
        bytes32[] memory _orderIds,
        bytes[] memory _ordersFillerData,
        uint256 _originChainId,
        bytes calldata extraArgs
    ) internal virtual override {
        (uint256 timestamp, uint256 value, address to, bytes memory sig) = abi.decode(extraArgs, (uint256, uint256, address, bytes));
        // if (dstAdapters[_originChainId] == address(0)) revert NoDstAdapter();
        // address to = dstAdapters[_originChainId];
        this.gmSend{value: value}(
          _originChainId,
          to,
          Router7683Message.encodeSettle(_orderIds, _ordersFillerData),
          timestamp,
          value,
          sig
        );
    }

    function _handleMessengerRefund(
        bytes32[] memory _orderIds,
        uint256 _originChainId,
        bytes calldata extraArgs
    ) internal virtual override {
        (uint256 timestamp, uint256 value, address to, bytes memory sig) = abi.decode(extraArgs, (uint256, uint256, address, bytes));
        // if (dstAdapters[_originChainId] == address(0)) revert NoDstAdapter();
        // address to = dstAdapters[_originChainId];
        this.gmSend(
          _originChainId,
          to,
          Router7683Message.encodeRefund(_orderIds),
          timestamp,
          value,
          sig
        );
    }

    function _gmReceive(
        uint256 srcChainId,
        uint256,
        bytes calldata message
    ) internal virtual override {
        (
            bool _settle,
            bytes32[] memory _orderIds,
            bytes[] memory _ordersFillerData
        ) = Router7683Message.decode(message);
        // uint256 _originChainId = domainToChainId[_origin];
        GhostGateway(hub7683).handleMessageRecieved(
            _settle,
            _orderIds,
            _ordersFillerData,
            srcChainId
        );
    }

    function quoteDstGasAndFees(
        uint256 dstChain,
        bytes calldata additionalArgs
    ) public view override returns (uint256 amount) {}

    function _messagingIdToChainId(
        bytes32 _messageId
    ) internal virtual override returns (uint256) {}

    function _chainIdToMessagingId(
        uint256 _chainIdId
    ) internal virtual override returns (bytes32) {}
}
