#!/bin/bash
set -e

if [[ -z $NET ]]; then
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
  /kujirad init "mayachain" --chain-id "$CHAIN_ID"
  rm -rf /root/.kujira/config/genesis.json

  if [[ $NET == "mainnet" ]]; then
    curl -fsSL -o /etc/kuji/genesis.json https://raw.githubusercontent.com/Team-Kujira/networks/master/mainnet/kaiyo-1.json
    cp /etc/kuji/genesis.json /root/.kujira/config/genesis.json
  fi
fi

cp /etc/kuji/app.toml /root/.kujira/config/app.toml

if [[ $NET == "mainnet" ]]; then
  curl -fsSL -o /root/.kujira/config/addrbook.json https://snapshots.polkachu.com/addrbook/kujira/addrbook.json
fi

sed -i '/^\[fastsync\]/,/version = "v0"/ s/version = "v0"/version = "v2"/' /root/.kujira/config/config.toml

exec /kujirad start --log_format json --rpc.laddr tcp://0.0.0.0:26657 --x-crisis-skip-assert-invariants "$@"

# if [ "$(echo "$1" | cut -c1)" = "-" ]; then
#   echo "$0: assuming arguments for kujirad"

#   set -- /kujirad start "$@"
# fi

# exec "$@"
