#!/usr/bin/env bash
set -e

source ./scripts/core.sh

echo "Maya only provides mainnet snapshots. Continue?"
confirm
NET="mainnet"

get_node_info_short

if ! node_exists; then
  die "No existing mayanode found, make sure this is the correct name"
fi

echo "=> Select snapshot type"
menu pruned pruned full
PREFIX=$MENU_SELECTED

HEIGHTS=$(curl -s "https://public-snapshots-mayanode.s3.amazonaws.com/?delimiter=%2F&prefix=${PREFIX}/" | grep -oP "(?<=<Prefix>${PREFIX}/)\d+" | sort -nr | head -n 5 | sort -n)
echo "=> Select snapshot height"
# trunk-ignore(shellcheck/SC2046,shellcheck/SC2086): Intentional word splitting
menu $(echo $HEIGHTS | awk '{print $NF}') $HEIGHTS
HEIGHT=$MENU_SELECTED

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

            if [[ "$PREFIX" == "pruned" && "$HEIGHT" -gt 8481732 ]]; then
              echo "Downloading snapshot..."
              aria2c \
                --split=16 --max-concurrent-downloads=16 --max-connection-per-server=16 \
                --continue --min-split-size=100M \
                --out="/root/\${HEIGHT}.tar.gz" \
                "https://public-snapshots-mayanode.s3.us-east-2.amazonaws.com/\${PREFIX}/\${HEIGHT}/\${HEIGHT}.tar.gz"

              echo "Extracting snapshot..."
              pigz -d -p 16 -c "/root/\${HEIGHT}.tar.gz" | tar xvf - -C /root/.mayanode/

              echo "Removing archive..."
              rm -f "/root/\${HEIGHT}.tar.gz"
            else
              echo "Pulling full snapshot from S3..."
              aws s3 cp "s3://public-snapshots-mayanode/\${PREFIX}/\${HEIGHT}" /root/.mayanode/data/ --recursive --no-sign-request
            fi
        env:
          - name: PREFIX
            value: "$PREFIX"
          - name: HEIGHT
            value: "$HEIGHT"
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
kubectl wait --for=condition=complete job/recover-mayanode -n "$NAME" --timeout=15m

echo "Cleaning up recovery job..."
kubectl delete job recover-mayanode -n "$NAME"

echo "Restarting mayanode..."
kubectl scale -n "$NAME" --replicas=1 deploy/mayanode --timeout=5m

echo "✅ Recovery complete and mayanode restarted"
