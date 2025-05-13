// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.25;

interface IMessenger {
    function handleMessengerSettlement(
        bytes32[] memory _orderIds,
        bytes[] memory _ordersFillerData,
        uint256 _originChainId,
        bytes calldata extraArgs
    ) external payable;

    function handleMessengerRefund(bytes32[] memory _orderIds, uint256 _originChainId, bytes calldata extraArgs)
        external
        payable;

    function quoteDstGasAndFees(uint256 dstChain, bytes calldata additionalArgs) external returns (uint256 amount);
}
