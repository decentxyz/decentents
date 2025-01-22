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

contract OwnableProxyAdmin is ProxyAdmin {
    constructor(address _owner) {
        _transferOwnership(_owner);
    }
}

/// @dev See the Solidity Scripting tutorial: https://book.getfoundry.sh/tutorials/solidity-scripting
contract DeployDecent7683 is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");

        string memory ROUTER_SALT = vm.envString("DECENT7683_SALT");
        address permit2 = vm.envAddress("PERMIT2");
        address proxyAdminOwner = vm.envOr("PROXY_ADMIN_OWNER", address(0));
        address owner = vm.envAddress("ROUTER_OWNER");

        vm.startBroadcast(deployerPrivateKey);

        ProxyAdmin proxyAdmin = new OwnableProxyAdmin{salt: keccak256(abi.encode(ROUTER_SALT))}(proxyAdminOwner);

        address routerImpl = address(new Decent7683{salt: keccak256(abi.encode(ROUTER_SALT))}(permit2));
        TransparentUpgradeableProxy proxy = new TransparentUpgradeableProxy{salt: keccak256(abi.encode(ROUTER_SALT))}(
            routerImpl,
            address(proxyAdmin),
            abi.encodeWithSelector(Decent7683.initialize.selector, address(0), address(0), owner)
        );

        vm.stopBroadcast();

        // solhint-disable-next-line no-console
        console2.log("Router Proxy:", address(proxy));
        console2.log("Implementation:", routerImpl);
        console2.log("ProxyAdmin:", address(proxyAdmin));
    }
}

contract ConnectHyperlaneMessenger is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");
        address routerProxy = vm.envAddress("ROUTER_PROXY");
        uint256[] memory chainIds = vm.envUint("CHAINIDS", ",");
        address[] memory defaultMessengers = vm.envAddress("MESSENGERS", ",");
        vm.startBroadcast(deployerPrivateKey);
        for (uint256 i = 0; i < defaultMessengers.length; i++) {
            Decent7683(routerProxy).addDefaultMessenger(chainIds[i], defaultMessengers[i]);
        }
        vm.stopBroadcast();
    }
}

contract DeployHyperlaneMessenger is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PK");

        string memory HYP_MESSENGER_SALT = vm.envString("HYPERLANE_MESSENGER_SALT");
        address mailbox = vm.envAddress("MAILBOX");
        address hub7683 = vm.envAddress("HUB7683");
        address proxyAdminOwner = vm.envOr("PROXY_ADMIN_OWNER", address(0));
        address owner = vm.envAddress("ROUTER_OWNER");
        uint256[] memory domains = vm.envUint("DOMAINS", ",");
        uint256[] memory chainIds = vm.envUint("CHAINIDS", ",");
        uint32[] memory _domains = new uint32[](domains.length);
        bytes32[] memory routers = new bytes32[](domains.length);
        GasRouter.GasRouterConfig[] memory gasConfigs = new GasRouter.GasRouterConfig[](domains.length);

        vm.startBroadcast(deployerPrivateKey);

        ProxyAdmin proxyAdmin = new OwnableProxyAdmin{salt: keccak256(abi.encode(HYP_MESSENGER_SALT))}(proxyAdminOwner);

        address routerImpl =
            address(new HyperlaneMessenger{salt: keccak256(abi.encode(HYP_MESSENGER_SALT))}(mailbox, hub7683));
        TransparentUpgradeableProxy proxy = new TransparentUpgradeableProxy{
            salt: keccak256(abi.encode(HYP_MESSENGER_SALT))
        }(
            routerImpl,
            address(proxyAdmin),
            abi.encodeWithSelector(HyperlaneMessenger.initialize.selector, address(0), address(0), owner)
        );

        for (uint256 i = 0; i < domains.length; i++) {
            routers[i] = TypeCasts.addressToBytes32(address(proxy));
            _domains[i] = uint32(domains[i]);
            // amount is based on gas report from tests multiply 2
            gasConfigs[i] = GasRouter.GasRouterConfig(_domains[i], 1070688);
            HyperlaneMessenger(address(proxy)).addDomain(chainIds[i], _domains[i]);
        }

        HyperlaneMessenger(address(proxy)).enrollRemoteRouters(_domains, routers);

        HyperlaneMessenger(address(proxy)).setDestinationGas(gasConfigs);

        vm.stopBroadcast();

        // solhint-disable-next-line no-console
        console2.log("Router Proxy:", address(proxy));
        console2.log("Implementation:", routerImpl);
        console2.log("ProxyAdmin:", address(proxyAdmin));
    }
}
