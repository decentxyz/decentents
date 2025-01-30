// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.25;

import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract MessagingRouter is OwnableUpgradeable {

    error NoRouterFound();
    error RouterAlreadyExists();

    mapping(uint256 chainId => address _defaultMessagingRouter) private _defaultMessagingRouter;
    mapping(address approvedRouters => bool) private _approvedRouter;

    uint256[48] private __GAP;

    // needs to be only owner
    function addDefaultMessenger(uint256 chainId, address defaultMessenger) public onlyOwner {
        if (_defaultMessagingRouter[chainId] != address(0)) revert RouterAlreadyExists();
        _defaultMessagingRouter[chainId] = defaultMessenger;
    }

    function getDefaultMessenger(uint256 chainId) public view returns (address defaultMessenger) {
        defaultMessenger = _defaultMessagingRouter[chainId];
        if (defaultMessenger == address(0)) revert NoRouterFound();
    }

    function updateDefaultMessenger(uint256 chainId, address defaultMessenger) public onlyOwner {
        if (_defaultMessagingRouter[chainId] == address(0)) revert NoRouterFound();
        _defaultMessagingRouter[chainId] = defaultMessenger;
    }

    function deleteDefaultMessenger(uint256 chainId) public onlyOwner {
        if (_defaultMessagingRouter[chainId] == address(0)) revert NoRouterFound();
        delete _defaultMessagingRouter[chainId];
    }

    function addApprovedRouter(address approvedRouter) public onlyOwner {
        if (_approvedRouter[approvedRouter]) revert RouterAlreadyExists();
        _approvedRouter[approvedRouter] = true;
    }

    function deleteApprovedRouter(address approvedRouter) public onlyOwner {
        if (_approvedRouter[approvedRouter] == false) revert NoRouterFound();
        delete _approvedRouter[approvedRouter];
    }

    function isApprovedRouter(address approvedRouter) public view returns (bool) {
        return _approvedRouter[approvedRouter];
    }
}
