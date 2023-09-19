#!/bin/bash

# initialize config
if [[ ! -f "/root/.kujira/config/app.toml" ]]; then
	cp /etc/kuji/app.toml /root/.kujira/config/app.toml
fi

exec /kujirad start --log_format json --rpc.laddr tcp://0.0.0.0:26657 --x-crisis-skip-assert-invariants "$@"
