// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.25;

import {GasRouter} from "@hyperlane-xyz/client/GasRouter.sol";
import {BaseMessenger} from "./BaseMessenger.sol";
import { TypeCasts } from "../libs/TypeCasts.sol";
import {Router7683Message} from "../libs/Route7683Message.sol";
import {GhostGateway} from "../GhostGateway.sol";

contract HyperlaneMessenger is GasRouter, BaseMessenger {
    mapping(uint256 chainId => uint32 domain) internal chainIdToDomain;
    mapping(uint32 domain => uint256 chainId) internal domainToChainId;

    error NoDomainFound();

    constructor(
        address _mailbox,
        address _hub7683
    ) BaseMessenger(_hub7683) GasRouter(_mailbox) {}

    /**
     * @notice Initializes the contract with HyperlaneConnectionClient contracts
     * @param _customHook used by the Router to set the hook to override with
     * @param _interchainSecurityModule The address of the local ISM contract
     * @param _owner The address with owner privileges
     */
    function initialize(
        address _customHook,
        address _interchainSecurityModule,
        address _owner
    ) external initializer {
        _MailboxClient_initialize(
            _customHook,
            _interchainSecurityModule,
            _owner
        );
    }

    function _handleMessengerSettlement(
        bytes32[] memory _orderIds,
        bytes[] memory _ordersFillerData,
        uint256 chainId,
        bytes calldata // extraArgs
    ) internal virtual override {
        uint32 originDomain = chainIdToDomain[chainId];
        if (originDomain == 0) revert NoDomainFound();
        _GasRouter_dispatch(
            originDomain,
            msg.value,
            Router7683Message.encodeSettle(_orderIds, _ordersFillerData),
            address(hook)
        );
    }

    function _handleMessengerRefund(
        bytes32[] memory _orderIds,
        uint256 chainId,
        bytes calldata // extraArgs
    ) internal virtual override {
        uint32 originDomain = chainIdToDomain[chainId];
        if (originDomain == 0) revert NoDomainFound();
        _GasRouter_dispatch(
            originDomain,
            msg.value,
            Router7683Message.encodeRefund(_orderIds),
            address(hook)
        );
    }

    /**
     * for incoming hyperlane messages + passing back to _messageRecievedHandle for standardized order settling/refunding
     */
    function _handle(
        uint32 _origin,
        bytes32,
        bytes calldata _message
    ) internal virtual override {
        (
            bool _settle,
            bytes32[] memory _orderIds,
            bytes[] memory _ordersFillerData
        ) = Router7683Message.decode(_message);
        uint256 _originChainId = domainToChainId[_origin];
        GhostGateway(hub7683).handleMessageRecieved(
            _settle,
            _orderIds,
            _ordersFillerData,
            _originChainId
        );
    }

    function addDomain(uint256 chainId, uint32 domain) public onlyOwner {
        chainIdToDomain[chainId] = domain;
        domainToChainId[domain] = chainId;
    }

    function removeDomain(uint256 chainId, uint32 domain) public onlyOwner {
        delete chainIdToDomain[chainId];
        delete domainToChainId[domain];
    }

    function quoteDstGasAndFees(
        uint256 dstChain,
        bytes calldata additionalArgs
    ) public view override returns (uint256 amount) {
        uint32 _destinationDomain = chainIdToDomain[dstChain];
        return _GasRouter_quoteDispatch(_destinationDomain, "", address(hook));
    }

    function _messagingIdToChainId(
        bytes32 _messageId
    ) internal virtual override returns (uint256) {
        return domainToChainId[TypeCasts.bytes32ToUint32(_messageId)];
    }

    function _chainIdToMessagingId(
        uint256 _chainId
    ) internal virtual override returns (bytes32) {
        return TypeCasts.uint32ToBytes32(chainIdToDomain[_chainId]);
    }
}
