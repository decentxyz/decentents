// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/stdUtils.sol";
import {Test, console, console2} from "forge-std/Test.sol";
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
import {UtbOrderParams, OrderData, OrderEncoder} from "../src/libs/OrderEncoder.sol";
import { TypeCasts } from "@hyperlane-xyz/libs/TypeCasts.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract GhostTest is Test {
    GhostGateway public ghostSrc;
    GhostGateway public ghostDst;
    GMAdapter public gm;
    address alice = makeAddr("ALICE");
    address bob = makeAddr("BOB");
    address fee_validator = makeAddr("SIGNER");
    address owner = makeAddr("OWNER");
    address relayer = makeAddr("RELAYER");
    address token_1;
    address token_2;
    uint256 srcChainid = 31337;

    function setUp() public {
        // create tokens
        token_1 = address(new ERC20("Token1", "TK1"));
        token_2 = address(new ERC20("Token2", "TK2"));
        deal(token_1, alice, 300);
        deal(token_1, bob, 300);
        deal(token_2, relayer, 300);

        // create ghost
        ghostSrc = new GhostGateway(0x000000000022D473030F116dDEE9F6B43aC78BA3);
        ghostSrc.initialize(owner);
        ghostDst = new GhostGateway(0x000000000022D473030F116dDEE9F6B43aC78BA3);
        ghostDst.initialize(owner);

        // create gm adapter + add as a messenger
        gm = new GMAdapter(address(ghostSrc),relayer, owner,fee_validator);
        vm.prank(owner);
        ghostSrc.addDefaultMessenger(srcChainid, address(gm));
        vm.prank(owner);
        ghostDst.addDefaultMessenger(srcChainid, address(gm));
        
    }

    function _gen_basic_order() private view returns (OnchainCrossChainOrder memory order) {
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
            srcChain: srcChainid, // TODO: see if this is possible?
            dstChain: srcChainid,
            fillDeadline: uint32(block.timestamp) + 20_000,
            fillers: fillers,
            data: abi.encode(utbOP)
        });

        order = OnchainCrossChainOrder({
            fillDeadline: uint32(block.timestamp) + 20_000,
            orderDataType: OrderEncoder.orderDataType(),
            orderData: abi.encode(od)
        });
    }

    function _simpleOpen() public returns (bytes32 orderId) {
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
    }

    function _simpleFill() public {
        OnchainCrossChainOrder memory order = _gen_basic_order(); 
        bytes32 orderId = _helperGetOrderId(OrderEncoder.decode(order.orderData));
        bool bypassUTB = true;
        bytes memory _fillerData = abi.encode(bypassUTB, TypeCasts.addressToBytes32(relayer));
        uint256 alice_balance = ERC20(token_2).balanceOf(alice);
        uint256 relayer_balance = ERC20(token_2).balanceOf(relayer);
        vm.startPrank(relayer);
        ERC20(token_2).approve(address(ghostDst), 50);
        ghostDst.fill(orderId, order.orderData, _fillerData);
        vm.stopPrank();
        assertEq(ERC20(token_2).balanceOf(address(relayer)), relayer_balance - 50);
        assertEq(ERC20(token_2).balanceOf(address(alice)), alice_balance + 50);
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

    // function test_handleSettlement() public {
    //     // counter.increment();
    //     // assertEq(counter.number(), 1);
    // }

    // function test_handleRefund() public {
    //     // counter.increment();
    //     // assertEq(counter.number(), 1);
    // }
}
