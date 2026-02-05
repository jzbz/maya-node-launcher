#!/usr/bin/env bash
set -e

source ./scripts/core.sh

echo "Maya only provides mainnet snapshots. Continue?"
confirm
NET="mainnet"

# R2 for pruned, S3 for full (until full is migrated to R2)
BASE_URL_R2="https://snapshots.mayadefi.io"
BASE_URL_S3="https://public-snapshots-mayanode.s3.us-east-2.amazonaws.com"
LISTING_URL_S3="https://public-snapshots-mayanode.s3.amazonaws.com"

get_node_info_short

if ! node_exists; then
  die "No existing mayanode found, make sure this is the correct name"
fi

echo "=> Select snapshot type"
menu pruned pruned full
PREFIX=$MENU_SELECTED

echo "=> Fetching latest snapshot height"
if [ "$PREFIX" = "pruned" ]; then
  BASE_URL="$BASE_URL_R2"
  HEIGHT=$(curl -fsSL "${BASE_URL_R2}/${PREFIX}/index.txt" | grep -oE '[0-9]+' | sort -nr | head -n 1)
else
  BASE_URL="$BASE_URL_S3"
  HEIGHT=$(curl -s "${LISTING_URL_S3}/?delimiter=%2F&prefix=${PREFIX}/" | grep -oP "(?<=<Prefix>${PREFIX}/)\d+" | sort -nr | head -n 1)
fi

if [ -z "$HEIGHT" ]; then
  die "No snapshot heights found for ${PREFIX}"
fi

echo "=> Using snapshot: $PREFIX / $HEIGHT"

# Stop mayanode
echo "Stopping mayanode..."
kubectl scale -n "$NAME" --replicas=0 deploy/mayanode --timeout=5m
kubectl wait --for=delete pods -l app.kubernetes.io/name=mayanode -n "$NAME" --timeout=5m || true

# Apply recovery job
echo "Creating recovery Job..."
cat <<EOF | kubectl apply -f -
apiVersion: batch/v1
kind: Job
metadata:
  name: recover-mayanode
  namespace: ${NAME}
spec:
  backoffLimit: 1
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: recover
        image: amazonlinux:2
        command:
          - /bin/bash
          - -c
          - |
            set -e
            echo "Installing dependencies..."
            amazon-linux-extras enable epel
            yum install -y epel-release
            yum install -y awscli pv tar gzip aria2 pigz

            echo "clearing existing data directory..."
            rm -rf /root/.mayanode/data/

            echo "Downloading snapshot..."
            aria2c \
              --split=16 --max-concurrent-downloads=16 --max-connection-per-server=16 \
              --continue --min-split-size=100M \
              --out="/root/\${HEIGHT}.tar.gz" \
              "\${BASE_URL}/\${PREFIX}/\${HEIGHT}/\${HEIGHT}.tar.gz"

            echo "Extracting snapshot..."
            pigz -d -p 16 -c "/root/\${HEIGHT}.tar.gz" | tar xvf - -C /root/.mayanode/

            echo "Removing archive..."
            rm -f "/root/\${HEIGHT}.tar.gz"
        env:
          - name: PREFIX
            value: "$PREFIX"
          - name: HEIGHT
            value: "$HEIGHT"
          - name: BASE_URL
            value: "$BASE_URL"
        volumeMounts:
          - mountPath: /root
            name: data
      volumes:
        - name: data
          persistentVolumeClaim:
            claimName: mayanode
EOF

# Wait and cleanup
echo "Waiting for recovery Job to complete..."
kubectl wait --for=condition=complete job/recover-mayanode -n "$NAME" --timeout=-1s

echo "Cleaning up recovery job..."
kubectl delete job recover-mayanode -n "$NAME"

echo "Restarting mayanode..."
kubectl scale -n "$NAME" --replicas=1 deploy/mayanode --timeout=5m

echo "✅ Recovery complete and mayanode restarted"
