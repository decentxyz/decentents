// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/stdUtils.sol";
import {Test, console, console2} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {GhostGateway} from "../src/GhostGateway.sol";
import {GMAdapter} from "../src/messengers/GMAdapter.sol";
import {
    OnchainCrossChainOrder,
    ResolvedCrossChainOrder,
    Output,
    FillInstruction,
    IOriginSettler,
    IDestinationSettler
} from "../src/ERC7683/IERC7683.sol";
import {Router7683Message} from "../src/libs/Route7683Message.sol";
import {UtbOrderParams, OrderData, OrderEncoder, OrderStatus } from "../src/libs/OrderEncoder.sol";
import { TypeCasts } from "@hyperlane-xyz/libs/TypeCasts.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract GhostTest is Test {
    GhostGateway public ghostSrc;
    GhostGateway public ghostDst;
    GMAdapter public gmSrc;
    GMAdapter public gmDst;
    address alice = makeAddr("ALICE");
    address solver = makeAddr("BOB");
    address owner = makeAddr("OWNER");
    address relayer = makeAddr("RELAYER");
    address fee_validator;
    uint256 fee_validator_pk;
    address token_1;
    address token_2;
    uint256 srcChainId = 31337;
    uint256 dstChainId = 31337;
    uint256 startingTimestamp = block.timestamp;

    function setUp() public {
        // create tokens
        token_1 = address(new ERC20("Token1", "TK1"));
        token_2 = address(new ERC20("Token2", "TK2"));
        deal(token_1, alice, 300);
        deal(token_2, solver, 300);
        deal(solver, 1 ether);

        // create ghost
        ghostSrc = new GhostGateway(0x000000000022D473030F116dDEE9F6B43aC78BA3);
        ghostSrc.initialize(owner);
        ghostDst = new GhostGateway(0x000000000022D473030F116dDEE9F6B43aC78BA3);
        ghostDst.initialize(owner);

        // setup signer
        (fee_validator, fee_validator_pk) = makeAddrAndKey("SIGNER");
        // create gm adapter + add as a messenger
        gmSrc = new GMAdapter(address(ghostSrc),relayer, owner,fee_validator);
        gmDst = new GMAdapter(address(ghostDst),relayer, owner,fee_validator);
        vm.startPrank(owner);
        ghostSrc.addDefaultMessenger(srcChainId, address(gmSrc));
        ghostSrc.addApprovedRouter(address(gmSrc));
        ghostDst.addDefaultMessenger(dstChainId, address(gmDst));
        ghostSrc.addApprovedRouter(address(gmDst));
        gmSrc.setPeer(dstChainId, address(gmDst));
        gmDst.setPeer(dstChainId, address(gmSrc));
    }

    function _gen_basic_order() internal view returns (OnchainCrossChainOrder memory order) {
        // struct UtbOrderParams {
        // bytes32 utb; // utb address, needed for tx execution
        // bytes32 paymentToken; // token needed for utb call
        // uint256 value; // msg.value or approval amount
        // bytes4 appId; // appId for call
        // bytes callData; // calldata for utb call
        // bool utbOnly; // if utbOnly, must fill order through the utb address
        // }
        UtbOrderParams memory utbOP = UtbOrderParams({
            utb: bytes32("ezTest"),
            paymentToken: TypeCasts.addressToBytes32(token_2),
            value: 100,
            appId: bytes4("1234"),
            callData: "",
            utbOnly: false
        });

        // "OrderData(",
        // "bytes32 sender,",
        // "bytes32 recipient,",
        // "bytes32 inputToken,",
        // "bytes32 outputToken,",
        // "uint256 amountIn,",
        // "uint256 amountOut,",
        // "uint256 srcChain,",
        // "uint256 dstChain,",
        // "uint32 fillDeadline,",
        // "bytes32[] fillers,",
        // "bytes data)"
        bytes32[] memory fillers = new bytes32[](0);
        OrderData memory od = OrderData({
            sender: TypeCasts.addressToBytes32(alice),
            recipient: TypeCasts.addressToBytes32(alice),
            inputToken: TypeCasts.addressToBytes32(token_1),
            outputToken: TypeCasts.addressToBytes32(token_2),
            amountIn: 100,
            amountOut: 50,
            srcChain: srcChainId, // TODO: see if this is possible?
            dstChain: dstChainId,
            fillDeadline: uint32(startingTimestamp) + 20_000,
            fillers: fillers,
            data: abi.encode(utbOP)
        });

        order = OnchainCrossChainOrder({
            fillDeadline: uint32(startingTimestamp) + 20_000,
            orderDataType: OrderEncoder.orderDataType(),
            orderData: abi.encode(od)
        });
    }

    function _simpleOpen() internal returns (bytes32 orderId) {
        OnchainCrossChainOrder memory order = _gen_basic_order(); 
        uint256 alice_balance = ERC20(token_1).balanceOf(alice);
        assertEq(ERC20(token_1).balanceOf(address(ghostSrc)), 0);
        vm.startPrank(alice);
        ERC20(token_1).approve(address(ghostSrc), 100);
        ghostSrc.open(order);
        vm.stopPrank();
        assertEq(ERC20(token_1).balanceOf(alice), alice_balance-100);
        assertEq(ERC20(token_1).balanceOf(address(ghostSrc)), 100);
        orderId = _helperGetOrderId(OrderEncoder.decode(order.orderData));
        // ghostSrc.orderStatus(orderId);
        assertEq(uint8(ghostSrc.orderStatus(orderId)),uint8(OrderStatus.OPENED));
    }

    function _simpleFill() internal {
        OnchainCrossChainOrder memory order = _gen_basic_order(); 
        bytes32 orderId = _helperGetOrderId(OrderEncoder.decode(order.orderData));
        bool bypassUTB = true;
        bytes memory _fillerData = abi.encode(bypassUTB, TypeCasts.addressToBytes32(solver));
        uint256 alice_balance = ERC20(token_2).balanceOf(alice);
        uint256 solver_balance = ERC20(token_2).balanceOf(solver);
        vm.startPrank(solver);
        ERC20(token_2).approve(address(ghostDst), 50);
        ghostDst.fill(orderId, order.orderData, _fillerData);
        vm.stopPrank();
        assertEq(ERC20(token_2).balanceOf(address(solver)), solver_balance - 50);
        assertEq(ERC20(token_2).balanceOf(address(alice)), alice_balance + 50);
        assertEq(uint8(ghostDst.orderStatus(orderId)),uint8(OrderStatus.FILLED));
    }

    function getSignature(bytes memory inputBytes) public view returns (bytes memory signature) {
        string memory BANNER = "\x19Ethereum Signed Message:\n32";

        bytes32 hash = keccak256(abi.encodePacked(BANNER, keccak256(inputBytes)));

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(fee_validator_pk, hash);

        signature = abi.encodePacked(r, s, v);
    }

    // function _simpleSettleDst() internal {
    //     OnchainCrossChainOrder memory order = _gen_basic_order();
    //     bytes32 _orderId = _helperGetOrderId(OrderEncoder.decode(order.orderData));
    //     bytes memory _fillerData = abi.encode(true, TypeCasts.addressToBytes32(solver));
    //     bytes32[] memory _orderIds = new bytes32[](1);
    //     _orderIds[0] = _orderId;
    //     bytes[] memory _ordersFillerData = new bytes[](1);
    //     _ordersFillerData[0] = _fillerData;
    //     bytes memory message = Router7683Message.encodeSettle(_orderIds, _ordersFillerData);
    //     uint256 timestamp = block.timestamp + 20_000;
    //     uint256 val = 0.01 ether;
    //     bytes memory sig = getSignature(abi.encode(dstChainId, address(ghostSrc), message, timestamp, val));
    //     // settle(bytes32[] calldata _orderIds, bytes calldata extraArgs)
    //     vm.prank(solver);
    //     ghostDst.settle{value: val}(_orderIds, abi.encode(timestamp,val,address(ghostSrc),sig));
    //     // (uint256 timestamp, bytes memory sig)
    //     // bytes memory extraArgs = abi.encode(, 'ah');
    //     assertEq(relayer.balance, 0.01 ether);
    //     assertEq(uint8(ghostDst.orderStatus(_orderId)),uint8(OrderStatus.SETTLED));
    // }

    function _simpleSettleDst() internal {
        OnchainCrossChainOrder memory order = _gen_basic_order();
        bytes32 _orderId = _helperGetOrderId(OrderEncoder.decode(order.orderData));
        bytes memory _fillerData = abi.encode(true, TypeCasts.addressToBytes32(solver));
        bytes32[] memory _orderIds = new bytes32[](1);
        _orderIds[0] = _orderId;
        bytes[] memory _ordersFillerData = new bytes[](1);
        _ordersFillerData[0] = _fillerData;
        bytes memory message = Router7683Message.encodeSettle(_orderIds, _ordersFillerData);
        uint256 timestamp = block.timestamp + 20_000;
        uint256 val = 0.01 ether;
        bytes memory sig = getSignature(abi.encode(dstChainId, address(gmSrc), message, timestamp, val));
        // settle(bytes32[] calldata _orderIds, bytes calldata extraArgs)
        vm.prank(solver);
        ghostDst.settle{value: val}(_orderIds, abi.encode(timestamp,val,address(gmSrc),sig));
        // (uint256 timestamp, bytes memory sig)
        // bytes memory extraArgs = abi.encode(, 'ah');
        assertEq(relayer.balance, 0.01 ether);
        assertEq(uint8(ghostDst.orderStatus(_orderId)),uint8(OrderStatus.SETTLED));
    }

    function _simpleSettleSrc() internal {
        OnchainCrossChainOrder memory order = _gen_basic_order();
        bytes32 _orderId = _helperGetOrderId(OrderEncoder.decode(order.orderData));
        bytes memory _fillerData = abi.encode(true, TypeCasts.addressToBytes32(solver));
        bytes32[] memory _orderIds = new bytes32[](1);
        _orderIds[0] = _orderId;
        bytes[] memory _ordersFillerData = new bytes[](1);
        _ordersFillerData[0] = _fillerData;
        bytes memory message = Router7683Message.encodeSettle(_orderIds, _ordersFillerData);
        uint256 solver_balance = ERC20(token_1).balanceOf(solver);
        vm.prank(relayer);
        gmSrc.gmReceive(srcChainId, address(gmDst), message);
        assertEq(ERC20(token_1).balanceOf(solver), solver_balance + 100);
        assertEq(uint8(ghostSrc.orderStatus(_orderId)),uint8(OrderStatus.SETTLED));
    }

    function _simpleRefundDst() internal {
        OnchainCrossChainOrder memory order = _gen_basic_order();
        bytes32 _orderId = _helperGetOrderId(OrderEncoder.decode(order.orderData));
        bytes32[] memory _orderIds = new bytes32[](1);
        _orderIds[0] = _orderId;
        OrderData[] memory _orderDatas = new OrderData[](1);
        _orderDatas[0] = OrderEncoder.decode(order.orderData);
        bytes memory message = Router7683Message.encodeRefund(_orderIds);
        uint256 timestamp = block.timestamp + 20_000;
        uint256 val = 0.01 ether;
        bytes memory sig = getSignature(abi.encode(dstChainId, address(gmSrc), message, timestamp, val));
        vm.prank(solver);
        ghostDst.refund{value: val}(_orderDatas, abi.encode(timestamp,val,address(gmSrc),sig));
        assertEq(relayer.balance, 0.01 ether);
        assertEq(uint8(ghostDst.orderStatus(_orderId)),uint8(OrderStatus.REFUNDED));
    }

    function _simpleRefundSrc() internal {
        OnchainCrossChainOrder memory order = _gen_basic_order();
        bytes32 _orderId = _helperGetOrderId(OrderEncoder.decode(order.orderData));
        // bytes memory _fillerData = abi.encode(true, TypeCasts.addressToBytes32(solver));
        bytes32[] memory _orderIds = new bytes32[](1);
        _orderIds[0] = _orderId;
        // bytes[] memory _ordersFillerData = new bytes[](1);
        // _ordersFillerData[0] = _fillerData;
        // bytes memory message = Router7683Message.encodeSettle(_orderIds, _ordersFillerData);
        bytes memory message = Router7683Message.encodeRefund(_orderIds);
        uint256 alice_balance = ERC20(token_1).balanceOf(alice);
        vm.prank(relayer);
        gmSrc.gmReceive(srcChainId, address(gmDst), message);
        assertEq(ERC20(token_1).balanceOf(alice), alice_balance + 100);
        assertEq(uint8(ghostSrc.orderStatus(_orderId)),uint8(OrderStatus.REFUNDED));
    }

    function _helperGetOrderId(OrderData memory orderData) internal pure returns (bytes32) {
        return OrderEncoder.id(orderData);
    }

    function test_Open() public {
        _simpleOpen();

    }

    function test_Fill() public {
        _simpleOpen();
        _simpleFill();
    }

    function test_handleSettlementDst() public {
        _simpleOpen();
        _simpleFill();
        _simpleSettleDst();
    }

    function test_handleSettlementSrc() public {
        _simpleOpen();
        _simpleFill();
        _simpleSettleDst();
        _simpleSettleSrc();
    }

    function test_handleRefund() public {
        _simpleOpen();
        vm.warp(block.timestamp + 20_001);
        _simpleRefundDst();
        _simpleRefundSrc();
    }


    // function test_Revert_handleRefundNoTime() public {
    //     _simpleOpen();
    //     // vm.warp(block.timestamp + 20_001);
    //     vm.expectRevert();
    //     _simpleRefundDst();
    //     _simpleRefundSrc();
    // }

    //     function test_Revert_handleRefund() public {
    //     _simpleOpen();
    //     _simpleFill();
    //     _simpleRefundDst();
    //     vm.expectRevert();
    //     _simpleRefundSrc();
    // }
}
