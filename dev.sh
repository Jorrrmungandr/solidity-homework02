#!/usr/bin/env bash
# 本地 Foundry 交互辅助脚本：在 Git Bash 中执行 `source dev.sh` 即可直接使用以下短命令：
#   start-anvil       启动本地链并把所有账户/私钥落盘到 anvil-accounts.json
#   deploy            部署 BeggingContract，生成 broadcast/ 并把合约地址写入 .env
#   donate 1 1.5      用 1 号账户捐赠 1.5 ETH
#   query 1           查询 1 号账户的累计捐赠（也可直接传 0x 地址）
#   rank              查看 Top 3 排行榜
#   withdraw          用 owner (0 号账户) 提款
#   info              查看当前 .env 里保存的合约地址与常用账户

RPC_URL="http://127.0.0.1:8545"

# Anvil 默认前 4 个账户（即使没读 json 也能兜底使用）
ADDR0="0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"
PK0="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
ADDR1="0x70997970C51812dc3A010C7d01b50e0d17dc79C8"
PK1="0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d"
ADDR2="0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC"
PK2="0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a"
ADDR3="0x90F79bf6EB2c4f870365E785982E1f101E93b906"
PK3="0x7c852118294e51e653712a81e05800f419141751be58f605c371e15141b007a6"

# 如果存在 .env 则自动加载
[ -f ".env" ] && source ".env"

start-anvil() {
  echo "正在启动 Anvil，账户与私钥将自动保存到 anvil-accounts.json ..."
  anvil --config-out anvil-accounts.json
}

deploy() {
  forge script script/Deploy.s.sol:DeployBegging \
    --rpc-url "$RPC_URL" \
    --private-key "$PK0" \
    --broadcast || return 1

  # 从 broadcast/Deploy.s.sol/31337/run-latest.json 提取部署的合约地址并落盘到 .env
  local deployed
  deployed=$(node -e '
    const fs = require("fs");
    const data = JSON.parse(fs.readFileSync("broadcast/Deploy.s.sol/31337/run-latest.json", "utf8"));
    const tx = data.transactions.find(t => t.transactionType === "CREATE");
    console.log(tx ? tx.contractAddress : "");
  ')

  if [ -n "$deployed" ]; then
    CONTRACT="$deployed"
    cat > .env <<EOF
RPC_URL=$RPC_URL
CONTRACT=$CONTRACT
ADDR0=$ADDR0
PK0=$PK0
ADDR1=$ADDR1
PK1=$PK1
ADDR2=$ADDR2
PK2=$PK2
ADDR3=$ADDR3
PK3=$PK3
EOF
    echo "=========================================="
    echo "合约已部署并落盘到 .env 和 broadcast/ :"
    echo "CONTRACT=$CONTRACT"
    echo "=========================================="
  else
    echo "未能在 broadcast 记录中找到合约地址。"
  fi
}

_get_pk() {
  local idx="$1"
  eval "echo \${PK${idx}}"
}

_get_addr() {
  local arg="$1"
  if [[ "$arg" == 0x* ]]; then
    echo "$arg"
  else
    eval "echo \${ADDR${arg}}"
  fi
}

donate() {
  local idx="${1:-1}"
  local eth="${2:-1}"
  local pk=$(_get_pk "$idx")
  [ -z "$CONTRACT" ] && [ -f ".env" ] && source ".env"
  echo "账户 #$idx 正在捐赠 $eth ETH 到 $CONTRACT ..."
  cast send "$CONTRACT" "donate()" --value "${eth}ether" --rpc-url "$RPC_URL" --private-key "$pk"
}

query() {
  local target="${1:-1}"
  local addr=$(_get_addr "$target")
  [ -z "$CONTRACT" ] && [ -f ".env" ] && source ".env"
  local wei
  wei=$(cast call "$CONTRACT" "getDonation(address)(uint256)" "$addr" --rpc-url "$RPC_URL")
  echo "地址 $addr 累计捐赠: $wei wei ($(cast from-wei "$wei") ETH)"
}

rank() {
  [ -z "$CONTRACT" ] && [ -f ".env" ] && source ".env"
  cast call "$CONTRACT" "getRankings()((address,uint256)[3])" --rpc-url "$RPC_URL"
}

withdraw() {
  [ -z "$CONTRACT" ] && [ -f ".env" ] && source ".env"
  echo "Owner (#0) 正在提款..."
  cast send "$CONTRACT" "withdraw()" --rpc-url "$RPC_URL" --private-key "$PK0"
}

info() {
  [ -f ".env" ] && cat .env || echo "尚未部署，请先运行 deploy"
}

echo "Foundry 本地调试助手已加载！可用命令: start-anvil | deploy | donate <编号> <ETH> | query <编号/地址> | rank | withdraw | info"
