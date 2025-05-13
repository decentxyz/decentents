// SPDX-License-Identifier: GPL-3.0
pragma solidity 0.8.25;

import {AccessControlDefaultAdminRules} from "@openzeppelin/contracts/access/AccessControlDefaultAdminRules.sol";

abstract contract Roles is AccessControlDefaultAdminRules {
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

    constructor(address admin)
        AccessControlDefaultAdminRules(24 hours, /* initialDelay */ admin /* initialDefaultAdmin */ )
    {}

    modifier onlyAdmin() {
        require(hasRole(DEFAULT_ADMIN_ROLE, msg.sender), "Only admin");
        _;
    }

    modifier onlyOperator() {
        require(hasRole(OPERATOR_ROLE, msg.sender), "only operator");
        _;
    }
}
