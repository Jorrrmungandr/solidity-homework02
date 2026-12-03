import { expect } from "chai";
import { network } from "hardhat";

// Hardhat 3 的标准写法：创建一个本地测试网络连接，并从中拿到 ethers 工具库
const { ethers } = await network.create();

// describe 用来把同一类测试用例分组（比如这里专门测 BeggingContract）
describe("BeggingContract", function () {
  // 声明在多个测试中会复用的变量
  let begging: any;
  let owner: any;
  let donor1: any;
  let donor2: any;
  let donor3: any;
  let donor4: any;

  // beforeEach 会在“每一个 it(...) 测试运行前”自动执行一次
  // 好处是每个测试都拿到一个全新的合约，互不干扰
  beforeEach(async function () {
    // 1. 获取 Hardhat 本地链内置的虚拟测试账户（默认有 20 个，每个自带 10000 ETH）
    //    第 1 个账户默认为合约部署者 (owner)
    [owner, donor1, donor2, donor3, donor4] = await ethers.getSigners();

    // 2. 部署合约：传入合约名字（不是文件名，而是 contract 后面的名字）
    begging = await ethers.deployContract("BeggingContract");
  });

  // it 定义一个具体的测试用例
  it("应该允许用户捐赠 ETH，并正确累加记录到 getDonation 中", async function () {
    // ethers.parseEther("1.0") 会把 1 ETH 转成 10^18 wei（Solidity 内部统一用 wei 计算）
    const amount1 = ethers.parseEther("1.0");
    const amount2 = ethers.parseEther("0.5");

    // .connect(donor1) 表示切换成 donor1 这个账户来调用合约
    // { value: amount1 } 是交易附带的 ETH（对应合约里的 msg.value）
    await begging.connect(donor1).donate({ value: amount1 });
    await begging.connect(donor1).donate({ value: amount2 });

    // 调用 view 查询函数，并用 expect(...).to.equal(...) 断言结果是否符合预期
    const total = await begging.getDonation(donor1.address);
    expect(total).to.equal(amount1 + amount2);

    // 顺便检查合约账户本身的余额是不是也变成了 1.5 ETH
    const contractBalance = await ethers.provider.getBalance(await begging.getAddress());
    expect(contractBalance).to.equal(amount1 + amount2);
  });

  it("非合约所有者调用 withdraw 应该被拦截（revert）", async function () {
    // 先让 donor1 捐 1 ETH
    await begging.connect(donor1).donate({ value: ethers.parseEther("1.0") });

    // 断言这笔交易会失败，并且报错信息匹配 onlyOwner 里的提示语
    await expect(
      begging.connect(donor1).withdraw()
    ).to.be.revertedWith("only owner can access this function");
  });

  it("合约所有者调用 withdraw 应该能提取所有资金", async function () {
    const amount1 = ethers.parseEther("1.0");
    const amount2 = ethers.parseEther("2.0");

    // 两个不同用户分别捐赠
    await begging.connect(donor1).donate({ value: amount1 });
    await begging.connect(donor2).donate({ value: amount2 });

    // changeEtherBalances 可以直接验证一次交易前后，多个地址的 ETH 余额变化
    // 注意：owner 发交易会扣一点点 gas，changeEtherBalances 会自动帮你扣掉 gas 来算净变化
    await expect(
      begging.connect(owner).withdraw()
    ).to.changeEtherBalances(
      ethers,
      [begging, owner],
      [-(amount1 + amount2), amount1 + amount2]
    );

    // 提款后合约余额应该归零（0n 表示 BigInt 类型的 0）
    const contractBalance = await ethers.provider.getBalance(await begging.getAddress());
    expect(contractBalance).to.equal(0n);
  });

  it("捐赠时应该触发 Donate 事件", async function () {
    const amount = ethers.parseEther("1.5");

    // to.emit(合约实例, "事件名").withArgs(参数1, 参数2)
    await expect(begging.connect(donor1).donate({ value: amount }))
      .to.emit(begging, "Donate")
      .withArgs(donor1.address, amount);
  });

  it("getRankings 应该按捐赠总额从高到低返回前 3 名，且同一人不重复上榜", async function () {
    // 4 个捐赠者分别捐款（donor1 捐两次，累计 3.0 ETH）
    await begging.connect(donor1).donate({ value: ethers.parseEther("1.0") });
    await begging.connect(donor2).donate({ value: ethers.parseEther("2.0") });
    await begging.connect(donor3).donate({ value: ethers.parseEther("0.5") });
    await begging.connect(donor4).donate({ value: ethers.parseEther("4.0") });
    await begging.connect(donor1).donate({ value: ethers.parseEther("2.0") });

    // 预期排名：#1 donor4 (4.0), #2 donor1 (3.0), #3 donor2 (2.0)
    const rankings = await begging.getRankings();

    expect(rankings[0].addr).to.equal(donor4.address);
    expect(rankings[0].amount).to.equal(ethers.parseEther("4.0"));

    expect(rankings[1].addr).to.equal(donor1.address);
    expect(rankings[1].amount).to.equal(ethers.parseEther("3.0"));

    expect(rankings[2].addr).to.equal(donor2.address);
    expect(rankings[2].amount).to.equal(ethers.parseEther("2.0"));
  });

  it("超过 7 天捐赠期后，调用 donate 应该失败", async function () {
    // Hardhat 本地链黑科技：让区块时间快进 8 天（单位：秒），并挖出一个新区块让时间生效
    const eightDays = 8 * 24 * 60 * 60;
    await ethers.provider.send("evm_increaseTime", [eightDays]);
    await ethers.provider.send("evm_mine", []);

    await expect(
      begging.connect(donor1).donate({ value: ethers.parseEther("1.0") })
    ).to.be.revertedWith("not in donation period");
  });
});
