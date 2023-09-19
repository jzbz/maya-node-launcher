#!/bin/bash

set -e

if [[ -z "$NET" ]]; then
  NET="mainnet"
fi

if [[ $NET == "mainnet" ]]; then
  CHAIN_ID="kaiyo-1"
elif [[ $NET == "testnet" ]]; then
  CHAIN_ID="harpoon-4"
elif [[ $NET == "mocknet" ]]; then
  CHAIN_ID="harpoon-2"
else
  CHAIN_ID="kaiyo-1"
fi

if [[ ! -f "/root/.kujira/config/genesis.json" ]]; then
  echo "Initializing kujira..."
  /kujirad init "mayachain" --chain-id "$CHAIN_ID"
  rm -rf /root/.kujira/config/genesis.json

  if [[ $NET == "mainnet" ]]; then
    curl -fsSL -o /etc/kuji/genesis.json https://raw.githubusercontent.com/Team-Kujira/networks/master/mainnet/kaiyo-1.json 
    cp /etc/kuji/genesis.json /root/.kujira/config/genesis.json
  fi
fi

echo "Copying app.toml..."
cp /etc/kuji/app.toml /root/.kujira/config/app.toml

curl -fsSL -o /root/.kujira/config/addrbook.json https://snapshots.polkachu.com/addrbook/kujira/addrbook.json

# Single command download and decompress
# curl -o - -L https://snapshots.polkachu.com/snapshots/kujira/kujira_14225844.tar.lz4 | lz4 -c -d - | tar -x -C $HOME/.kujira

# KJ Nodes snapshot
# wget https://snapshots.kjnodes.com/kujira/snapshot_latest.tar.lz4

# Polkachu snapshot
# wget -O kujira_14225844.tar.lz4 https://snapshots.polkachu.com/snapshots/kujira/kujira_14225844.tar.lz4

# If copied from Dockerfile (to reduce testing time)
# lz4 -v -c -d kujira.tar.lz4  | tar -x -C /root/.kujira

if [ "$(echo "$1" | cut -c1)" = "-" ]; then
  echo "$0: assuming arguments for kujirad"

  set -- /kujirad start "$@"
fi

exec "$@"
