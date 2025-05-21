// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.25 <0.9.0;

import {DecentScript} from "./DecentScript.sol";
import {console2} from "forge-std/console2.sol";

import {TypeCasts} from "@hyperlane-xyz/libs/TypeCasts.sol";
import {GasRouter} from "@hyperlane-xyz/client/GasRouter.sol";
import {TransparentUpgradeableProxy} from "@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol";

import {GhostGateway} from "../src/GhostGateway.sol";
import {GMAdapter} from "../src/messengers/GMAdapter.sol";
import {HyperlaneMessenger} from "../src/messengers/HyperlaneMessenger.sol";
import {OwnableProxyAdmin} from "./OwnableProxyAdmin.sol";
import {ProxyAdmin} from "@openzeppelin/contracts/proxy/transparent/ProxyAdmin.sol";

/// @dev See the Solidity Scripting tutorial: https://book.getfoundry.sh/tutorials/solidity-scripting
// forge script script/DeployGhostGateway.sol:DeployGhostGateway --chain base --rpc-url $BASE_RPC_URL --etherscan-api-key $BASESCAN_API_KEY --broadcast --verify -vvvv
contract DeployGhostGateway is DecentScript {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");

        // string memory ROUTER_SALT = vm.envString("GhostGateway_SALT");
        string memory ROUTER_SALT = "GHOSTv01";
        // address permit2 = vm.envAddress("PERMIT2");
        address permit2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
        // address proxyAdminOwner = vm.envOr("PROXY_ADMIN_OWNER", address(0));
        // address owner = vm.envAddress("ROUTER_OWNER");
        address proxyAdminOwner = getProxyAdminOwner();
        address routerOwner = getRouterOwner();
        console2.log("deploying w owner ", routerOwner);

        vm.startBroadcast(deployerPrivateKey);

        ProxyAdmin proxyAdmin = new OwnableProxyAdmin{salt: keccak256(abi.encode(ROUTER_SALT))}(proxyAdminOwner);
        // ProxyAdmin proxyAdmin = OwnableProxyAdmin(0x2c82525E59982e06FbB1A7d5B157C6F268De0fB4);

        address routerImpl = address(new GhostGateway{salt: keccak256(abi.encode(ROUTER_SALT))}(permit2));
        TransparentUpgradeableProxy proxy = new TransparentUpgradeableProxy{salt: keccak256(abi.encode(ROUTER_SALT))}(
            routerImpl, address(proxyAdmin), abi.encodeWithSelector(GhostGateway.initialize.selector, routerOwner)
        );

        vm.stopBroadcast();

        // solhint-disable-next-line no-console
        console2.log("Router Proxy:", address(proxy));
        console2.log("Implementation:", routerImpl);
        console2.log("ProxyAdmin:", address(proxyAdmin));
    }
}

contract DeployGhostMessenger is DecentScript {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");
        uint256 chainId = block.chainid;
        string memory ROUTER_SALT = "GHOSTv01";
        address hub7683 = getRouterProxy(chainId);
        address relayer = getRelayer();
        address fee_validator = getFeeSigner();
        address routerOwner = getRouterOwner();

        vm.startBroadcast(deployerPrivateKey);
        GMAdapter gmMessenger =
            new GMAdapter{salt: keccak256(abi.encode(ROUTER_SALT))}(hub7683, relayer, routerOwner, fee_validator);
        vm.stopBroadcast();
        console2.log("deployed gmAdapter with address: ", address(gmMessenger));
    }
}

contract Link is DecentScript {
    function run() public {
        // ADD GHOST ADDRESS HERE FOR CHAIN:
        uint256 chainId = block.chainid;
        address gmAddress = getGmAdapter(chainId);
        GMAdapter ghostSrc = GMAdapter(gmAddress);
        address hub7683 = getRouterProxy(chainId);
        uint256[] memory chainIds = getChainIds(chainId);
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");

        vm.startBroadcast(deployerPrivateKey);
        for (uint256 i = 0; i < chainIds.length; i++) {
            uint256 dstChainId = chainIds[i];
            address dstGmAdapter = getGmAdapter(dstChainId);
            GhostGateway(hub7683).addDefaultMessenger(dstChainId, address(dstGmAdapter));
            ghostSrc.setPeer(dstChainId, dstGmAdapter);
        }
        GhostGateway(hub7683).addApprovedRouter(gmAddress);

        vm.stopBroadcast();
        // ghostSrc.addDefaultMessenger(srcChainId, address(gmSrc));
        // ghostSrc.addApprovedRouter(address(gmSrc));
        // ghostSrc.addApprovedRouter(address(gmDst));
        // gmSrc.setPeer(dstChainId, address(gmDst));
    }
}

contract LinkOneChain is DecentScript {
    function run() public {
        // ADD GHOST ADDRESS HERE FOR CHAIN:
        uint256 chainId = block.chainid;
        address gmAddress = getGmAdapter(chainId);
        GMAdapter ghostSrc = GMAdapter(gmAddress);
        address hub7683 = getRouterProxy(chainId);
        // uint256[] memory chainIds = getChainIds(chainId);
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");

        vm.startBroadcast(deployerPrivateKey);
        uint256 dstChainId = 161803;
        address dstGmAdapter = getGmAdapter(dstChainId);
        GhostGateway(hub7683).addDefaultMessenger(dstChainId, address(dstGmAdapter));
        ghostSrc.setPeer(dstChainId, dstGmAdapter);

        vm.stopBroadcast();
        // GhostGateway(hub7683).addApprovedRouter(gmAddress);
        // ghostSrc.addDefaultMessenger(srcChainId, address(gmSrc));
        // ghostSrc.addApprovedRouter(address(gmSrc));
        // ghostSrc.addApprovedRouter(address(gmDst));
        // gmSrc.setPeer(dstChainId, address(gmDst));
    }
}

contract ConnectHyperlaneMessenger is DecentScript {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");
        uint256 chainId = block.chainid;
        // address routerProxy = getRouterProxy(chainId);
        address hyperlaneProxy = getHyperlaneProxy(chainId);
        uint256[] memory chainIds = getChainIds(chainId);
        // just insert it here
        // address defaultMessenger = 0x7A9b634eEC15757484479cf4E4Aa5F1a8E06eD4d;
        uint32[] memory domains = getDomains(chainId);
        bytes32[] memory hyperlaneRouters = getHyperlaneRouters(chainId);
        GasRouter.GasRouterConfig[] memory gasConfigs = new GasRouter.GasRouterConfig[](domains.length);
        vm.startBroadcast(deployerPrivateKey);
        for (uint256 i = 0; i < chainIds.length; i++) {
            // GhostGateway(routerProxy).addDefaultMessenger(chainIds[i], defaultMessenger);
            gasConfigs[i] = GasRouter.GasRouterConfig(domains[i], 1070688);
        }
        HyperlaneMessenger(address(hyperlaneProxy)).enrollRemoteRouters(domains, hyperlaneRouters);
        HyperlaneMessenger(address(hyperlaneProxy)).setDestinationGas(gasConfigs);
        vm.stopBroadcast();
    }
}

contract DeployHyperlaneMessenger is DecentScript {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");
        uint256 chainId = block.chainid;
        string memory HYP_MESSENGER_SALT = "ghostv0";
        address mailbox = getMailbox(chainId);
        address hub7683 = getRouterProxy(chainId);
        address routerOwner = getRouterOwner();
        uint32[] memory domains = getDomains(chainId);
        uint256[] memory chainIds = getChainIds(chainId);
        // bytes32[] memory hyperlaneRouters = getHyperlaneRouters(chainId);
        // GasRouter.GasRouterConfig[] memory gasConfigs = new GasRouter.GasRouterConfig[](domains.length);

        vm.startBroadcast(deployerPrivateKey);

        address proxyAdminAddress = getProxyAdmin(chainId);

        address routerImpl =
            address(new HyperlaneMessenger{salt: keccak256(abi.encode(HYP_MESSENGER_SALT))}(mailbox, hub7683));
        TransparentUpgradeableProxy hyperlaneProxy = new TransparentUpgradeableProxy{
            salt: keccak256(abi.encode(HYP_MESSENGER_SALT))
        }(
            routerImpl,
            proxyAdminAddress,
            abi.encodeWithSelector(HyperlaneMessenger.initialize.selector, address(0), address(0), routerOwner)
        );

        for (uint256 i = 0; i < domains.length; i++) {
            // amount is based on gas report from tests multiply 2

            HyperlaneMessenger(address(hyperlaneProxy)).addDomain(chainIds[i], domains[i]);
            // can comment out if want to, tldr is will make this the default messenger for the chains
            GhostGateway(hub7683).addDefaultMessenger(chainIds[i], address(hyperlaneProxy));
        }
        GhostGateway(hub7683).addApprovedRouter(address(hyperlaneProxy));
        // HyperlaneMessenger(address(hyperlaneProxy)).enrollRemoteRouters(domains, hyperlaneRouters);
        // HyperlaneMessenger(address(hyperlaneProxy)).setDestinationGas(gasConfigs);

        vm.stopBroadcast();

        // solhint-disable-next-line no-console
        console2.log("Implementation:", routerImpl);
        console2.log("MessengerProxy:", address(hyperlaneProxy));
        console2.log("ProxyAdmin:", proxyAdminAddress);
    }
}
