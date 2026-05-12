#!/usr/bin/env bash

source ./scripts/core.sh

get_node_info_short

[ "$NODE_ADDRESS" != "" ] && unset NODE_ADDRESS
read -r -p "=> Enter MAYANode address to leave: " node_address
NODE_ADDRESS=${node_address:-$NODE_ADDRESS}
echo

echo "=> Sending leave for node address $boldyellow$NODE_ADDRESS$reset. The node will be marked to leave the active set on next churn."
echo
confirm

kubectl exec -it -n "$NAME" -c mayanode deploy/mayanode -- /kube-scripts/retry.sh /kube-scripts/leave.sh "$NODE_ADDRESS"
