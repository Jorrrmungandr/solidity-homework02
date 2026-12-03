# 打赏合约 BeggingContract（Solidity 作业 02）

一个"乞讨合约"：任何人在 7 天募捐期内往合约里捐 ETH，合约维护**捐赠总额 Top 3 排行榜**，到期后只有 owner 能把合约里的钱全部提走。

Hardhat 3（mocha + ethers v6 + TypeScript）+ Foundry（`forge-std`、`anvil` 本地链）双工具链。

## 合约要点

| 设计点 | 做法 | 为什么 |
|---|---|---|
| 募捐期 | `startTime = block.timestamp`，`endTime = startTime + 7 days`，`limitedTime` 修饰符拦截 | 时间判断集中在修饰符里，业务函数不用重复写 |
| 捐款记账 | `mapping(address => uint) donations` 累计总额（不是最后一笔） | 排行榜按"累计捐了多少"排，同一人多次捐要累加 |
| 排行榜 | 定长 `Donation[3] rankings` + 命中即更新 + 冒泡调整（最多 2 次交换） | 固定只要前 3，定长数组省 gas，不用动态扩容 |
| 同一人不重复上榜 | 先线性扫 3 个槽位，命中就更新金额再冒泡 | 否则同一人反复捐会占满 Top 3 |
| 提现 | `onlyOwner` + `owner.call{value: balance}("")` | 只允许 owner，用 `call` 而不是 `transfer`（没有 2300 gas 限制） |

## 文件

```
contracts/BeggingContract.sol   # 合约本体（状态变量 / 事件 / 修饰符 / 核心函数 / 内部辅助）
test/BeggingContract.ts         # 6 条 mocha 测试（捐赠累加、权限、事件、排行榜、时间窗）
script/Deploy.s.sol             # Foundry 部署脚本
hardhat.config.ts               # Hardhat 3 配置（0.8.39；hardhatMainnet / hardhatOp / sepolia）
foundry.toml                    # Foundry 配置（src=contracts, libs=node_modules）
dev.sh                          # anvil 交互助手：source dev.sh 后用 start-anvil / deploy / donate / query / rank / withdraw
```

## 跑测试

```bash
npm install
npx hardhat test           # 全部
npx hardhat test mocha     # 只跑 TS 测试
npx hardhat test solidity  # 只跑 Solidity 测试
```

实测输出：

```
  BeggingContract
    ✔ 应该允许用户捐赠 ETH，并正确累加记录到 getDonation 中
    ✔ 非合约所有者调用 withdraw 应该被拦截（revert）
    ✔ 合约所有者调用 withdraw 应该能提取所有资金
    ✔ 捐赠时应该触发 Donate 事件
    ✔ getRankings 应该按捐赠总额从高到低返回前 3 名，且同一人不重复上榜
    ✔ 超过 7 天捐赠期后，调用 donate 应该失败

  6 passing (84ms)
```

## 本地手动玩一遍（anvil）

```bash
source dev.sh
start-anvil            # 起本地链，账户落盘到 anvil-accounts.json
deploy                 # 部署合约，地址写入 .env
donate 1 1.5           # 用 1 号账户捐 1.5 ETH
query 2                # 查 2 号账户累计捐赠
rank                   # 看 Top 3
withdraw               # owner 提款
```

> `dev.sh` 里写死的私钥是 **anvil 的公开测试私钥**（官方文档里就有，只对本地链有效），不是任何真实账户的密钥。
