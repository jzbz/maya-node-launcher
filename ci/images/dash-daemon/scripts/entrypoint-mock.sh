#!/bin/bash

SIGNER_NAME="${SIGNER_NAME:=mayachain}"
SIGNER_PASSWD="${SIGNER_PASSWD:=password}"
MASTER_ADDR="${DASH_MASTER_ADDR:=yZnyJAdouDu3gmAuhG3dTc66hroS4AXxnL}"
BLOCK_TIME=${BLOCK_TIME:=1}
RPC_PORT=${RPC_PORT:=19898}

configPath="/home/dash/.dashcore/dash.conf"

write_dashd_config() {
  echo "Writing config file to: $configPath"
  tee "$configPath" >/dev/null <<EOF
regtest=1
[regtest]
  printtoconsole=1
  txindex=1
  rest=1
  server=1
  logips=1
  printpriority=1
  watchquorums=1
  allowprivatenet=1
  addressindex=1
  spentindex=1
  rpcuser=$SIGNER_NAME
  rpcpassword=$SIGNER_PASSWD
  rpcallowip=0.0.0.0/0
  bind=0.0.0.0:19899
  rpcbind=0.0.0.0:$RPC_PORT
  rpcport=$RPC_PORT
EOF
}

generate_blocks() {
  dash-cli importprivkey 93QEdCzUrzMRsnbx2YuF6MsNjxQA6iWSrv9e2wX4NM4UmYzUsLn

  sleep 5
  dash-cli generatetoaddress 100 $MASTER_ADDR &> /dev/null
  sleep $BLOCK_TIME

  while true; do
    dash-cli generatetoaddress 1 $MASTER_ADDR &> /dev/null
    sleep $BLOCK_TIME
  done &
}

write_dashd_config
generate_blocks

# When specifying the docker "entrypoint" the default "command" is ignored. This
# will default to running `dashd` in this instance.
if [[ -z "$@" ]]; then
  dashd
else
  exec "$@"
fi
