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
HEIGHTS=$(curl -s https://public-snapshots-mayanode.s3.amazonaws.com/\?delimiter=%2F\&prefix="${PREFIX}"/ | grep -oP "(?<=<Prefix>${PREFIX}/)\d+")
echo "=> Select snapshot height"
# trunk-ignore(shellcheck/SC2046,shellcheck/SC2086): Intentional word splitting
menu $(echo $HEIGHTS | awk '{print $NF}') $HEIGHTS
HEIGHT=$MENU_SELECTED

# stop mayanode
echo "stopping mayanode..."
kubectl scale -n "$NAME" --replicas=0 deploy/mayanode --timeout=5m
kubectl wait --for=delete pods -l app.kubernetes.io/name=mayanode -n "$NAME" --timeout=5m >/dev/null 2>&1 || true

# create recover pod
echo "creating recover pod"
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: recover-mayanode
  namespace: $NAME
spec:
  containers:
  - name: recover
    image: amazon/aws-cli:latest
    command:
      - tail
      - -f
      - /dev/null
    volumeMounts:
    - mountPath: /root
      name: data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: mayanode
EOF

# reset node state
echo "waiting for recover pod to be ready..."
kubectl wait --for=condition=ready pods/recover-mayanode -n "$NAME" --timeout=5m >/dev/null 2>&1

if [[ "$PREFIX" == "pruned" && "$HEIGHT" -gt 8481732 ]]; then
  echo "installing dependencies..."
  kubectl exec -n "${NAME}" -it recover-mayanode -- sh -c 'amazon-linux-extras enable epel && yum install -y epel-release && yum install -y pv tar gzip aria2 pigz'

  #kubectl exec -n "$NAME" -it recover-mayanode -- aws s3 cp "s3://public-snapshots-mayanode/$PREFIX/$HEIGHT/$HEIGHT.tar.gz" /root/${HEIGHT}.tar.gz  --no-sign-request
  echo "downloading snapshot..."
  kubectl exec -n "${NAME}" -it recover-mayanode -- aria2c \
    --split=16 --max-concurrent-downloads=16 --max-connection-per-server=16 \
    --continue --min-split-size=100M --out="/root/${HEIGHT}.tar.gz" \
    "https://public-snapshots-mayanode.s3.us-east-2.amazonaws.com/$PREFIX/$HEIGHT/$HEIGHT.tar.gz"

  echo "extracting snapshot..."
  kubectl exec -n "${NAME}" -it recover-mayanode -- sh -c "pigz -d -p 32 -c /aws/root/${HEIGHT}.tar.gz | tar xvf - -C /root/.mayanode/"

  echo "removing snapshot..."
  kubectl exec -n "${NAME}" -it recover-mayanode -- rm -rf "/aws/root/${HEIGHT}.tar.gz"
else
  echo "pulling maya snapshot..."
  kubectl exec -n "$NAME" -it recover-mayanode -- aws s3 cp "s3://public-snapshots-mayanode/$PREFIX/$HEIGHT" /root/.mayanode/data/ --recursive --no-sign-request
fi

echo "=> ${boldgreen}Proceeding to clean up recovery pod and restart mayanode$reset"
confirm

echo "cleaning up recover pod"
kubectl -n "$NAME" delete pod/recover-mayanode

# start mayanode
kubectl scale -n "$NAME" --replicas=1 deploy/mayanode --timeout=5m
