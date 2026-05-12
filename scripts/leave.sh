#!/usr/bin/env bash

source ./scripts/core.sh

get_node_info_short

NODE_ADDRESS=$(kubectl exec -n "$NAME" -c mayanode deploy/mayanode -- sh -c 'echo "$SIGNER_PASSWD" | mayanode keys show "$SIGNER_NAME" -a --keyring-backend file 2>/dev/null')

if [ -z "$NODE_ADDRESS" ]; then
  echo "Could not resolve MAYANode address from pod $NAME" >&2
  exit 1
fi

echo "=> Sending leave tx for node $boldyellow$NODE_ADDRESS$reset. The node will be marked to leave the active set on next churn."
echo
confirm

kubectl exec -it -n "$NAME" -c mayanode deploy/mayanode -- /kube-scripts/retry.sh /kube-scripts/leave.sh
