#!/usr/bin/env bash

set -eo pipefail

# Download zcash parameters if not already present
zcash-fetch-params

# Ensure config file exists
touch /srv/zcashd/.zcash/zcash.conf

exec zcashd -printtoconsole "$@"
