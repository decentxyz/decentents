// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.25;

import { Base7683 } from "./Base7683.sol";
import { OrderData, OrderEncoder, OrderStatus } from "./libs/OrderEncoder.sol";
import { Router7683Message} from "./libs/Route7683Message.sol";
import {TypeCasts} from "./libs/TypeCasts.sol";
import {IMessenger} from "./messengers/IMessenger.sol";

contract GhostGateway is Base7683 {
    // ============ Libraries ============

    // ============ Constants ============

    // ============ Public Storage ============

    // ============ Mutable Storage ============

    // ============ Upgrade Gap ============

    uint256[47] private __GAP;

    // ============ Events ============

    // ============ Errors ============

    error InvalidOrderOrigin();

    error OnlyApprovedRouter(address router);

    // ============ Modifiers ============

    // ============ Constructor ============

    constructor(
        address _permit2
    ) Base7683(_permit2) {}

    // ============ Initializers ============

    // /**
    //  * @notice Initializes the contract with HyperlaneConnectionClient contracts
    //  * @param _customHook used by the Router to set the hook to override with
    //  * @param _interchainSecurityModule The address of the local ISM contract
    //  * @param _owner The address with owner privileges
    //  */
    function initialize(address owner) external initializer {
        __Ownable_init();
        _transferOwnership(owner);
    }

    // ============ Internal Functions ============

    function handleMessageRecieved(
        bool _settle,
        bytes32[] memory _orderIds,
        bytes[] memory _ordersFillerData,
        uint256 _msgOriginChainId
    ) public {
        if (!isApprovedRouter(msg.sender)) revert OnlyApprovedRouter(msg.sender);
        for (uint i = 0; i < _orderIds.length; i++) {
            // check if the order is opened to ensure it belongs to this domain, skip otherwise
            if (orderStatus[_orderIds[i]] != OrderStatus.OPENED) continue;

            if (_settle) {
                (,bytes32 _receiver) = abi.decode(_ordersFillerData[i], (bool, bytes32));
                _settleOrder(
                    _orderIds[i],
                    _receiver,
                    _msgOriginChainId
                );
            } else {
                _refundOrder(_orderIds[i], _msgOriginChainId);
            }
        }
    }

    function _handleSettlement(
        bytes32[] memory _orderIds,
        bytes[] memory _ordersFillerData,
        address _messagingRouter,
        bytes calldata extraArgs
    ) internal virtual override {
        uint256 originChain = orders[_orderIds[0]].srcChain;
        IMessenger(_messagingRouter).handleMessengerSettlement{value: msg.value}(
            _orderIds,
            _ordersFillerData,
            originChain,
            extraArgs
        );
    }

    function _handleRefund(
        bytes32[] memory _orderIds,
        address _messagingRouter,
        bytes calldata extraArgs
    ) internal virtual override {
        uint256 originChain = orders[_orderIds[0]].srcChain;
        IMessenger(_messagingRouter).handleMessengerRefund{value: msg.value}(
            _orderIds,
            originChain,
            extraArgs
        );
    }

    function _mustHaveRemoteCounterpart(
        uint256 _chainId
    ) internal view virtual override returns (bytes32) {
        return TypeCasts.addressToBytes32(getDefaultMessenger(_chainId));
    }
}
