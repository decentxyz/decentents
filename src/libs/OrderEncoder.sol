// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.25;

struct OrderData {
    bytes32 sender;
    bytes32 recipient; // recipient address
    bytes32 inputToken; // input token for order (note, this is the escrow token and not necessarily the user starting token)
    bytes32 outputToken;
    uint256 amountIn;
    uint256 amountOut;
    uint256 srcChain; // standardizing to 256, to be mapped to lz or hyperlane or decent
    uint256 dstChain; // standardizing to 256, to be mapped to lzId or hyperlaneId or decent
    uint32 fillDeadline;
    bytes32[] fillers; // empty if can be filled by anyone
    bytes data; // UtbOrderParams
}

struct UtbOrderParams {
    bytes32 utb; // utb address, needed for tx execution
    bytes32 paymentToken; // token needed for utb call
    uint256 value; // msg.value or approval amount
    bytes4 appId; // appId for call
    bytes callData; // calldata for utb call
    bool utbOnly; // if utbOnly, must fill order through the utb address
}

enum OrderStatus {
    UNFILLED,
    OPENED,
    FILLED,
    SETTLED,
    REFUNDED
}

library OrderEncoder {
    bytes constant ORDER_DATA_TYPE = abi.encodePacked(
        "OrderData(",
        "bytes32 sender,",
        "bytes32 recipient,",
        "bytes32 inputToken,",
        "bytes32 outputToken,",
        "uint256 amountIn,",
        "uint256 amountOut,",
        "uint256 srcChain,",
        "uint256 dstChain,",
        "uint32 fillDeadline,",
        "bytes32[] fillers,",
        "bytes data)"
    );

    bytes32 constant ORDER_DATA_TYPE_HASH = keccak256(ORDER_DATA_TYPE);

    function orderDataType() internal pure returns (bytes32) {
        return ORDER_DATA_TYPE_HASH;
    }

    function id(OrderData memory order) internal pure returns (bytes32) {
        return keccak256(encode(order));
    }

    function encode(OrderData memory order) internal pure returns (bytes memory) {
        return abi.encode(order);
    }

    function decode(bytes memory orderBytes) internal pure returns (OrderData memory) {
        (OrderData memory orderData) = abi.decode(orderBytes, (OrderData));

        return orderData;
    }

    function decodeUtbParams(bytes memory utbOrderBytes) internal pure returns (UtbOrderParams memory) {
        (UtbOrderParams memory utbOrderParams) = abi.decode(utbOrderBytes, (UtbOrderParams));
        return utbOrderParams;
    }
}
