// SPDX-License-Identifier: GPL-3.0
pragma solidity 0.8.24;

import {Roles} from "./Roles.sol";

contract ContractOwned is Roles {
    address public selectedContract;


    event SetContract(address selectedContract);

    error InvalidContract();

    constructor() Roles(msg.sender) {}

    /**
     * @dev Limit access to the approved selectedContract.
     */
    modifier onlyContract() {
        require(msg.sender == selectedContract, "Only selectedContract");
        _;
    }

    /**
     * @dev Sets the approved caller.
     * @param _contract The address of the caller.
     */
    function setContract(address _contract) public onlyAdmin {
        if (_contract == address(0) || _contract.code.length == 0) revert InvalidContract();
        selectedContract = payable(_contract);
        emit SetContract(_contract);
    }
}
