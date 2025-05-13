// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.25;

import {IMessenger} from "./IMessenger.sol";

abstract contract BaseMessenger is IMessenger {
    modifier onlyHub() {
        require(msg.sender == hub7683, "Only selectedContract");
        _;
    }

    address public immutable hub7683;

    constructor(address _hub7683) {
        hub7683 = _hub7683;
    }

    function handleMessengerSettlement(
        bytes32[] memory _orderIds,
        bytes[] memory _ordersFillerData,
        uint256 _originChainId,
        bytes calldata extraArgs
    ) public payable onlyHub {
        _handleMessengerSettlement(_orderIds, _ordersFillerData, _originChainId, extraArgs);
    }

    function handleMessengerRefund(bytes32[] memory _orderIds, uint256 _originChainId, bytes calldata extraArgs)
        public
        payable
        onlyHub
    {
        _handleMessengerRefund(_orderIds, _originChainId, extraArgs);
    }

    function _handleMessengerSettlement(
        bytes32[] memory _orderIds,
        bytes[] memory _ordersFillerData,
        uint256 _originChainId,
        bytes calldata extraArgs
    ) internal virtual;

    function _handleMessengerRefund(bytes32[] memory _orderIds, uint256 _originChainId, bytes calldata extraArgs)
        internal
        virtual;

    function _messagingIdToChainId(bytes32 _messageId) internal virtual returns (uint256);
    function _chainIdToMessagingId(uint256 _chainIdId) internal virtual returns (bytes32);

    function quoteDstGasAndFees(uint256 dstChain, bytes calldata additionalArgs)
        public
        view
        virtual
        returns (uint256 amount);
}
