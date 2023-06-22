#!/bin/bash

thornode render-config

cp /etc/thornode/app.toml /root/.thornode/config/app.toml

export SIGNER_NAME
export SIGNER_PASSWD

exec thornode start --log_level info --log_format plain --rpc.laddr tcp://0.0.0.0:26657 --p2p.laddr tcp://0.0.0.0:26656
