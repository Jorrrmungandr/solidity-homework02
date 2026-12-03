// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/src/Script.sol";
import {BeggingContract} from "../contracts/BeggingContract.sol";

contract DeployBegging is Script {
    function run() external returns (BeggingContract) {
        vm.startBroadcast();
        BeggingContract begging = new BeggingContract();
        vm.stopBroadcast();
        return begging;
    }
}
