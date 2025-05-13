// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.25 <0.9.0;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";

import {TypeCasts} from "@hyperlane-xyz/libs/TypeCasts.sol";
import {GasRouter} from "@hyperlane-xyz/client/GasRouter.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";

import {GhostGateway} from "../src/GhostGateway.sol";
import {HyperlaneMessenger} from "../src/messengers/HyperlaneMessenger.sol";

struct DecentChainData {
    uint256 chainId;
    uint32 domain;
    address gmAdapter;
    address implementation;
    address mailbox;
    MessengerData[] messengers;
    string name;
    address proxyAdmin;
    address routerProxy;
}

struct MessengerData {
    address implementation;
    string messengerName;
    address messengerProxy;
}

struct Deployment {
    address FEE_SIGNER;
    address PROXY_ADMIN_OWNER;
    address RELAYER;
    address ROUTER_OWNER;
    DecentChainData[] chainData;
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
        uint256 length = deployment.chainData.length;
        domains = new uint32[](length);
        for (uint256 i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            domains[i] = chainData.domain;
        }
    }

    function getRouters() public view returns (bytes32[] memory routers) {
        Deployment memory deployment = readDeployments();
        uint256 length = deployment.chainData.length;
        routers = new bytes32[](length);
        for (uint256 i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            routers[i] = TypeCasts.addressToBytes32(chainData.routerProxy);
        }
    }

    function getChainIds() public view returns (uint256[] memory chainIds) {
        Deployment memory deployment = readDeployments();
        uint256 length = deployment.chainData.length;
        chainIds = new uint256[](length);
        for (uint256 i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            chainIds[i] = chainData.chainId;
        }
    }

    function getDomains(uint256 chainId) public view returns (uint32[] memory domains) {
        Deployment memory deployment = readDeployments();
        uint256 length = deployment.chainData.length;
        domains = new uint32[](length - 1);
        uint256 j = 0;
        for (uint256 i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            if (chainData.chainId == chainId) continue;
            domains[j] = chainData.domain;
            j++;
        }
    }

    function getHyperlaneRouters(uint256 chainId) public view returns (bytes32[] memory routers) {
        Deployment memory deployment = readDeployments();
        uint256 length = deployment.chainData.length;
        routers = new bytes32[](length - 1);
        uint256 j = 0;
        for (uint256 i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            address hyperlaneRouter = chainData.messengers[0].messengerProxy;
            if (chainData.chainId == chainId) continue;
            routers[j] = TypeCasts.addressToBytes32(hyperlaneRouter);
            j++;
        }
    }

    function getChainIds(uint256 chainId) public view returns (uint256[] memory chainIds) {
        Deployment memory deployment = readDeployments();
        uint256 length = deployment.chainData.length;
        chainIds = new uint256[](length - 1);
        uint256 j = 0;
        for (uint256 i = 0; i < length; i++) {
            DecentChainData memory chainData = deployment.chainData[i];
            if (chainData.chainId == chainId) continue;
            chainIds[j] = chainData.chainId;
            j++;
        }
    }

    function getMailbox(uint256 chainId) public view returns (address) {
        Deployment memory deployment = readDeployments();
        for (uint256 i = 0; i < deployment.chainData.length; i++) {
            if (deployment.chainData[i].chainId == chainId) {
                return deployment.chainData[i].mailbox;
            }
        }
        revert("no mailbox found");
    }

    function getRouterProxy(uint256 chainId) public view returns (address) {
        Deployment memory deployment = readDeployments();
        for (uint256 i = 0; i < deployment.chainData.length; i++) {
            if (deployment.chainData[i].chainId == chainId) {
                return deployment.chainData[i].routerProxy;
            }
        }
        revert("no hub found");
    }

    function getGmAdapter(uint256 chainId) public view returns (address) {
        Deployment memory deployment = readDeployments();
        for (uint256 i = 0; i < deployment.chainData.length; i++) {
            if (deployment.chainData[i].chainId == chainId) {
                return deployment.chainData[i].gmAdapter;
            }
        }
        revert("no gmadapter found");
    }

    function getHyperlaneProxy(uint256 chainId) public view returns (address) {
        Deployment memory deployment = readDeployments();
        for (uint256 i = 0; i < deployment.chainData.length; i++) {
            if (deployment.chainData[i].chainId == chainId) {
                return deployment.chainData[i].messengers[0].messengerProxy;
            }
        }
        revert("no hub found");
    }

    function getProxyAdmin(uint256 chainId) public view returns (address) {
        Deployment memory deployment = readDeployments();
        for (uint256 i = 0; i < deployment.chainData.length; i++) {
            if (deployment.chainData[i].chainId == chainId) {
                return deployment.chainData[i].proxyAdmin;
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

    function getRelayer() public view returns (address) {
        Deployment memory deployment = readDeployments();
        return deployment.RELAYER;
    }

    function getFeeSigner() public view returns (address) {
        Deployment memory deployment = readDeployments();
        return deployment.FEE_SIGNER;
    }
}
