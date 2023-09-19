#!/bin/bash

# initialize config

if [[ ! -d "/root/.kujira/config" ]]; then
    mkdir -p /root/.kujira/config
fi

if [[ ! -f "/root/.kujira/config/app.toml" ]]; then
	cp /etc/kuji/app.toml /root/.kujira/config/app.toml
fi

curl -fsSL -o /etc/kuji/genesis.json https://raw.githubusercontent.com/Team-Kujira/networks/master/mainnet/kaiyo-1.json
ls /etc/kuji

cp /etc/kuji/genesis.json /root/.kujira/config/genesis.json

cat /root/.kujira/config/client.toml

sed -i 's/^seeds =.*/seeds = "ea9f295fe14768c35ff05870098fbd7bf860836d@seed.kujira.mintserve.org:31897,ade4d8bc8cbe014af6ebdf3cb7b1e9ad36f412c0@seeds.polkachu.com:11856"/' $HOME/.kujira/config/config.toml


RPC=https://rpc-kujira.mintthemoon.xyz:443
LATEST_HEIGHT=$(curl -s $RPC/block | jq -r .result.block.header.height)
TRUST_HEIGHT=$((LATEST_HEIGHT - 2000))
TRUST_HASH=$(curl -s "$RPC/block?height=$TRUST_HEIGHT" | jq -r .result.block_id.hash)
sed -i.bak -E "s|^(enable[[:space:]]+=[[:space:]]+).*$|\1true| ; \
s|^(rpc_servers[[:space:]]+=[[:space:]]+).*$|\1\"$RPC,$RPC\"| ; \
s|^(trust_height[[:space:]]+=[[:space:]]+).*$|\1$TRUST_HEIGHT| ; \
s|^(trust_hash[[:space:]]+=[[:space:]]+).*$|\1\"$TRUST_HASH\"|" "$HOME/.kujira/config/config.toml"

exec /kujirad start --halt-height $LATEST_HEIGHT

mv $HOME/.kujira/config/config.toml.bak $HOME/.kujira/config/config.toml

exec /kujirad start

