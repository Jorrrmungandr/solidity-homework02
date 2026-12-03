// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

struct Donation {
    address addr;
    uint amount;
}

contract BeggingContract {
    // ==========================================
    // 1. 状态变量 (State Variables)
    // ==========================================
    address public owner;
    mapping(address => uint) donations;
    Donation[3] rankings;
    uint public startTime;
    uint public endTime;

    // ==========================================
    // 2. 事件 (Events) & 修饰符 (Modifiers) & 构造函数 (Constructor)
    // ==========================================
    event Donate(address indexed donator, uint amount);

    modifier onlyOwner() {
        require(msg.sender == owner, "only owner can access this function");
        _;
    }

    modifier limitedTime() {
        require(
            block.timestamp >= startTime && block.timestamp <= endTime,
            "not in donation period"
        );
        _;
    }

    constructor() {
        owner = msg.sender;
        startTime = block.timestamp;
        endTime = startTime + 7 days;
    }

    // ==========================================
    // 3. 核心功能函数 (Core Functions)
    // ==========================================
    function donate() public payable limitedTime {
        require(msg.value > 0, "invalid donation amount");
        donations[msg.sender] += msg.value;
        _updateRankings(msg.sender, donations[msg.sender]);
        emit Donate(msg.sender, msg.value);
    }

    function withdraw() public onlyOwner {
        (bool success, ) = owner.call{value: address(this).balance}("");
        require(success, "withdraw failed");
    }

    function getDonation(address donator) public view returns (uint) {
        return donations[donator];
    }

    function getRankings() public view returns (Donation[3] memory) {
        return rankings;
    }

    // ==========================================
    // 4. 内部辅助函数 (Internal Helpers)
    // ==========================================
    function _updateRankings(address donor, uint totalAmount) internal {
        // 第 1 步：检查 donor 是否已经在前 3 名中
        bool found = false;
        for (uint256 i = 0; i < 3; ++i) {
            if (rankings[i].addr == donor) {
                rankings[i].amount = totalAmount;
                found = true;
                break;
            }
        }

        // 如果不在前 3 名中，看看是否超过了目前的第 3 名（索引 2）
        if (!found) {
            if (totalAmount <= rankings[2].amount) {
                return; // 没进前 3，直接结束
            }
            rankings[2] = Donation(donor, totalAmount);
        }

        // 第 2 步：从后往前“冒泡”调整顺序（最多交换 2 次即可保持降序）
        for (uint256 i = 2; i > 0; --i) {
            if (rankings[i].amount > rankings[i - 1].amount) {
                Donation memory temp = rankings[i - 1];
                rankings[i - 1] = rankings[i];
                rankings[i] = temp;
            }
        }
    }
}
