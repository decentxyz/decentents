// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.25 <0.9.0;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";

import {TypeCasts} from "@hyperlane-xyz/libs/TypeCasts.sol";
import {GasRouter} from "@hyperlane-xyz/client/GasRouter.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";

import {Decent7683} from "../src/Decent7683.sol";
import {HyperlaneMessenger} from "../src/messengers/HyperlaneMessenger.sol";

struct DecentChainData {
    string name;
    address router_Proxy;
    address implementation;
    address proxyAdmin;
    address mailbox;
    uint32 domain;
    uint256 chainId;
}

struct Deployment {
    address PROXY_ADMIN_OWNER;
    address ROUTER_OWNER;
    DecentChainData[] chainData; 
    string[] chains;

}

/// @dev See the Solidity Scripting tutorial: https://book.getfoundry.sh/tutorials/solidity-scripting
// forge script --chain base --etherscan-api-key $BASESCAN_API_KEY --broadcast --verify -vvv
contract DecentScript is Script {
    function readDeployments() public view returns (Deployment memory deployment) {
        string memory root = vm.projectRoot();
        string memory path = string.concat(root, "/deployments/addresses.json");
        string memory json = vm.readFile(path);
        bytes memory data = vm.parseJson(json);
        deployment = abi.decode(data, (Deployment));
    }

    function getDomains() public view returns (uint32[] memory domains) {
        Deployment memory deployment = readDeployments();
        uint256 length = deployment.chains.length;
        domains = new uint32[](deployment.chains.length);
        for (uint i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            domains[i] = chainData.domain;
        }
    }

    function getRouters() public view returns (bytes32[] memory routers) {
        Deployment memory deployment = readDeployments();
        uint256 length = deployment.chains.length;
        routers = new bytes32[](deployment.chains.length);
        for (uint i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            routers[i] = TypeCasts.addressToBytes32(chainData.router_Proxy);
        }
    }

    function getChainIds() public view returns (uint256[] memory chainIds) {
        Deployment memory deployment = readDeployments();
        uint256 length = deployment.chains.length;
        chainIds = new uint256[](deployment.chains.length);
        for (uint i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            chainIds[i] = chainData.chainId;
        }
    }

    function getMailbox(uint256 chainId) public view returns (address) {
        Deployment memory deployment = readDeployments();
        for (uint i = 0; i < deployment.chains.length; i++) {
            if (deployment.chainData[i].chainId == chainId) {
                return deployment.chainData[i].mailbox;
            }
        }
        revert("no mailbox found");
    }

    function getHub(uint256 chainId) public view returns (address) {
        Deployment memory deployment = readDeployments();
        for (uint i = 0; i < deployment.chains.length; i++) {
            if (deployment.chainData[i].chainId == chainId) {
                return deployment.chainData[i].router_Proxy;
            }
        }
        revert("no hub found");
    }

    function getRouterOwner() public view returns (address) {
        Deployment memory deployment = readDeployments();
        return deployment.ROUTER_OWNER;
    }


    function getProxyAdminOwner() public view returns (address) {
        Deployment memory deployment = readDeployments();
        return deployment.PROXY_ADMIN_OWNER;
    }
}
