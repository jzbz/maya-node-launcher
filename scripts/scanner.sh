#!/usr/bin/env bash

source ./scripts/core.sh

get_node_info_short

kubectl exec -it -n "$NAME" deploy/bifrost -- curl http://127.0.0.1:6040/status/scanner
