#!/bin/bash

SIGNER_NAME="${SIGNER_NAME:=mayachain}"
SIGNER_PASSWD="${SIGNER_PASSWD:=password}"
RPC_PORT=${RPC_PORT:=9998}

configPath="/home/dash/.dashcore/dash.conf"

write_dashd_config() {
  echo "Writing config file to: $configPath"
  tee "$configPath" >/dev/null <<EOF
  printtoconsole=1
  rest=1
  server=1
  txindex=1
  addressindex=1
  reindex=1
  spentindex=1
  rpcconnect=0.0.0.0
  rpcuser=$SIGNER_NAME
  rpcpassword=$SIGNER_PASSWD
  rpcallowip=10.0.0.0/8
  bind=0.0.0.0:9999
  rpcbind=0.0.0.0:$RPC_PORT
  rpcport=$RPC_PORT
EOF
}

write_dashd_config
exec "$@"
