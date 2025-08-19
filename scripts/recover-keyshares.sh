#!/usr/bin/env bash

source ./scripts/core.sh

get_node_info_short

# Get mnemonic from k8s secret
MNEMONIC=$(kubectl get -n "$NAME" secrets/mayanode-mnemonic --template="{{.data.mnemonic}}" | base64 --decode)
if [ -z "$MNEMONIC" ]; then
  echo "Error: Could not retrieve mnemonic from kubernetes secret"
  exit 1
fi

# Get node address from mayanode
# trunk-ignore(shellcheck/SC2016)
NODE_ADDRESS=$(kubectl exec -n "$NAME" deploy/mayanode -- sh -c 'echo "$SIGNER_PASSWD" | mayanode keys show mayachain --keyring-backend file 2>&1' | grep "address:" | awk '{print $2}')
if [ -z "$NODE_ADDRESS" ]; then
  echo "Error: Could not retrieve node address"
  exit 1
fi

# Get vault pubkey from environment variable or prompt
if [ -z "$VAULT_PUBKEY" ]; then
  echo "=> Enter the vault pubkey to recover (you can find this from the node's membership array)"
  read -r VAULT_PUBKEY
  if [ -z "$VAULT_PUBKEY" ]; then
    echo "Error: Vault pubkey is required"
    exit 1
  fi
fi

# Set default endpoint
ENDPOINT=${ENDPOINT:-"https://mayanode.mayachain.info"}

echo "=> Recovering keyshares for:"
echo "   Node: $NODE_ADDRESS"
echo "   Vault: $VAULT_PUBKEY"
echo "   Endpoint: $ENDPOINT"
echo

# Define the expected output filename format: {node_address}-localstate-{vault_pubkey}.json
BACKUP_FILENAME="${NODE_ADDRESS}-localstate-${VAULT_PUBKEY}.json"

# Run the recovery tool inside the mayanode container
echo "=> Running recovery tool inside mayanode container..."
OUTPUT=$(kubectl exec -n "$NAME" deploy/mayanode -- recover-keyshare-backup \
  -endpoint "$ENDPOINT" \
  -node "$NODE_ADDRESS" \
  -vault "$VAULT_PUBKEY" \
  -mnemonic "$MNEMONIC" 2>&1)

RESULT=$?

# Check if the command succeeded
if [ $RESULT -eq 0 ]; then
  echo "=> Recovery tool completed successfully"

  # Check if backup file exists in the container
  if kubectl exec -n "$NAME" deploy/mayanode -- test -f "$BACKUP_FILENAME" 2>/dev/null; then
    echo "=> Copying backup file from container to local filesystem..."

    # Get the actual pod name for kubectl cp (kubectl cp doesn't work with deploy/ syntax)
    POD_NAME=$(kubectl get pod -n "$NAME" -l app.kubernetes.io/name=mayanode -o jsonpath='{.items[0].metadata.name}')
    if [ -z "$POD_NAME" ]; then
      echo "=> Error: Could not find mayanode pod"
      exit 1
    fi

    # Copy the backup file from container to local
    kubectl cp -n "$NAME" "$POD_NAME:$BACKUP_FILENAME" "./$BACKUP_FILENAME"

    if [ -f "$BACKUP_FILENAME" ]; then
      echo
      echo "=> Keyshare recovery completed successfully"
      echo "=> Output file: $BACKUP_FILENAME"
      # trunk-ignore(shellcheck/SC2012)
      echo "=> File size: $(ls -lh "$BACKUP_FILENAME" | awk '{print $5}')"

      # Clean up the file from the container
      kubectl exec -n "$NAME" deploy/mayanode -- rm -f "$BACKUP_FILENAME" 2>/dev/null || true
    else
      echo "=> Error: Failed to copy backup file from container"
      exit 1
    fi
  else
    echo
    echo "=> Recovery tool ran successfully but no backup file was created"
    echo "=> This may indicate the vault has no keyshare backup available"
    echo "=> Tool output:"
    echo "$OUTPUT"
  fi
else
  echo
  echo "=> Keyshare recovery failed"
  echo "=> Error output:"
  echo "$OUTPUT" | tail -10
  exit 1
fi
