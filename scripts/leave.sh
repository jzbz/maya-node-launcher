#!/usr/bin/env bash

source ./scripts/core.sh

get_node_info_short

# shellcheck disable=SC2016  # $SIGNER_PASSWD / $SIGNER_NAME expand inside the pod, not here
NODE_ADDRESS=$(kubectl exec -n "$NAME" -c mayanode deploy/mayanode -- sh -c 'echo "$SIGNER_PASSWD" | mayanode keys show "$SIGNER_NAME" -a --keyring-backend file 2>/dev/null')

if [ -z "$NODE_ADDRESS" ]; then
  echo "Could not resolve MAYANode address from pod $NAME" >&2
  exit 1
fi

NODE_STATUS=$(curl -sL --fail -m 10 "https://mayanode.mayachain.info/mayachain/node/$NODE_ADDRESS" | jq -r '.status // "unknown"')
BOND_ADDRESS=$(curl -sL --fail -m 10 "https://mayanode.mayachain.info/mayachain/node/$NODE_ADDRESS" | jq -r '.bond_address // "unknown"')

echo "=> Node:        $boldyellow$NODE_ADDRESS$reset"
echo "=> Status:      $NODE_STATUS"
echo "=> Bond addr:   $BOND_ADDRESS"
echo
if [ "$BOND_ADDRESS" != "$NODE_ADDRESS" ]; then
  echo "${boldyellow}WARNING:${reset} bond_address differs from the pod signer."
  echo "Per Maya docs, LEAVE must be sent from the original bond address."
  echo "This tx will likely be ignored by the chain."
  echo
fi
cat <<EOF
${boldyellow}This is the LEAVE process documented at:${reset}
  https://docs.mayaprotocol.com/node-docs/mayanodes/leaving

  - If status is Active:   this first LEAVE marks the node to churn out (takes hours).
                           Run \`make leave\` again once status becomes Disabled to
                           complete the unbond.
  - If status is Disabled: this second LEAVE completes the unbond and returns the bond.
  - The node-address will be ${boldyellow}permanently jailed${reset} — this key can never
    operate a node again.

EOF
confirm

kubectl exec -it -n "$NAME" -c mayanode deploy/mayanode -- /kube-scripts/retry.sh /kube-scripts/leave.sh
