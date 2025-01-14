// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.25;

struct OrderData {
    bytes32 sender; // zero address if can be filled by anyone; otherwise check for target relayer
    bytes32 recipient; // recipient address
    bytes32 utb; // utb address, needed for tx execution
    bytes32 inputToken;
    bytes32 outputToken;
    uint256 amountIn;
    uint256 amountOut;
    uint256 value; // if native > 0 && inputToken != zeroAddress 
    uint256 senderNonce; // needed? 
    uint256 srcChain; // standardizing to 256, to be mapped to lz or hyperlane or decent
    uint256 dstChain; // standardizing to 256, to be mapped to lzId or hyperlaneId or decent
    uint256 destinationDomain;
    uint32 fillDeadline;
    bytes data; // corresponding data for utb function call
    bool utbOnly; // if utbOnly, must fill order through the utb address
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
        "uint256 value",
        "uint256 senderNonce,",
        "uint256 originDomain,",
        "uint256 destinationDomain,",
        "uint32 fillDeadline,",
        "bytes data",
        "bool utbOnly)"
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
}
