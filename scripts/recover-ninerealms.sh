#!/usr/bin/env bash

set -e

# check jq is available for JSON parsing
if ! command -v jq >/dev/null 2>&1; then
  echo "=> jq command not found, please install jq"
  exit 1
fi

NET=mainnet

source ./scripts/core.sh

get_node_info_short

API_BASE="https://snapshot-api.liquify.com"
read -r -p "=> Enter API base URL [${API_BASE}]: " api_base
API_BASE=${api_base:-${API_BASE}}
echo

NETWORK="thorchain"

# fetch available types for thorchain from the API
echo "=> Fetching available snapshot types..."
TYPES_JSON=$(curl -sf "${API_BASE}/networks/${NETWORK}/types") ||
  die "Failed to fetch types for network ${NETWORK}"

readarray -t SNAP_TYPES < <(
  echo "${TYPES_JSON}" | jq -r '.types[]'
)

if [[ ${#SNAP_TYPES[@]} -eq 0 ]]; then
  die "No snapshot types available for network ${NETWORK}"
fi

# default to pruned type
SNAP_TYPE="mainnet-pruned"
echo "=> Using snapshot type: ${SNAP_TYPE}"

# get all available snapshots from the API
echo "=> Fetching available snapshots..."
SNAPSHOTS_JSON=$(curl -sf "${API_BASE}/files/by-network/${NETWORK}?type=${SNAP_TYPE}") ||
  die "Failed to fetch snapshots from ${API_BASE}"

# extract heights (sorted by block_height descending, top 20)
readarray -t HEIGHTS < <(
  echo "${SNAPSHOTS_JSON}" | jq -r '.files | sort_by(-.block_height) | .[0:20] | .[].block_height'
)

if [[ ${#HEIGHTS[@]} -eq 0 ]] || [[ -z ${HEIGHTS[0]} ]]; then
  die "No snapshots found for network=${NETWORK} type=${SNAP_TYPE}"
fi

echo "=> Select block height to recover"
# shellcheck disable=SC2068
menu "${HEIGHTS[0]}" ${HEIGHTS[@]}
HEIGHT=${MENU_SELECTED}

# look up the file ID for the selected height
FILE_ID=$(echo "${SNAPSHOTS_JSON}" | jq -r \
  --argjson h "${HEIGHT}" '.files[] | select(.block_height == $h) | .id' | head -n 1)

if [[ -z ${FILE_ID} ]]; then
  die "Could not find file ID for height ${HEIGHT}"
fi

# request signed download URLs
echo "=> Requesting download URLs..."
DOWNLOAD_JSON=$(curl -sf -X POST "${API_BASE}/files/${FILE_ID}/download-url") ||
  die "Failed to get download URLs from ${API_BASE}"

# extract available regions
readarray -t REGIONS < <(
  echo "${DOWNLOAD_JSON}" | jq -r '.urls | keys[]'
)

if [[ ${#REGIONS[@]} -eq 0 ]]; then
  die "No download URLs returned by the API"
fi

# let the user pick a region, or use all as mirrors
ALL_REGIONS="all (use all regions as mirrors)"
echo "=> Select download region"
menu "${ALL_REGIONS}" "${ALL_REGIONS}" "${REGIONS[@]}"
SELECTED_REGION=${MENU_SELECTED}

if [[ ${SELECTED_REGION} == "${ALL_REGIONS}" ]]; then
  readarray -t DOWNLOAD_URLS < <(
    echo "${DOWNLOAD_JSON}" | jq -r '.urls | to_entries[].value'
  )
else
  readarray -t DOWNLOAD_URLS < <(
    echo "${DOWNLOAD_JSON}" | jq -r --arg r "${SELECTED_REGION}" '.urls[$r]'
  )
fi

# determine the file extension from the first URL (strip query params)
FIRST_URL_PATH="${DOWNLOAD_URLS[0]%%\?*}"
FILE_EXT="${FIRST_URL_PATH##*.}"
# handle compound extensions like tar.gz, tar.zst
case "${FIRST_URL_PATH}" in
  *.tar.gz) FILE_EXT="tar.gz" ;;
  *.tar.zst) FILE_EXT="tar.zst" ;;
  *.tar.lz4) FILE_EXT="tar.lz4" ;;
  *.tar) FILE_EXT="tar" ;;
  *) ;;
esac
SNAP_FILE="${HEIGHT}.${FILE_EXT}"

echo "=> Recovering snapshot at height ${HEIGHT} on thornode-daemon in ${boldgreen}${NAME}${reset}"
echo "   Using ${#DOWNLOAD_URLS[@]} download source(s)"
confirm

# stop thornode-daemon
echo "stopping thornode-daemon..."
kubectl scale -n "${NAME}" --replicas=0 deploy/thornode-daemon --timeout=5m
kubectl wait --for=delete pods -l app.kubernetes.io/name=thornode-daemon -n "${NAME}" --timeout=5m >/dev/null 2>&1 || true

# create recover pod
echo "creating recover pod"
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: recover-thornode-daemon
  namespace: $NAME
spec:
  containers:
  - name: recover
    image: alpine:latest@sha256:4edbd2beb5f78b1014028f4fbb99f3237d9561100b6881aabbf5acce2c4f9454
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
      claimName: thornode-daemon
EOF

# reset node state
echo "waiting for recover pod to be ready..."
kubectl wait --for=condition=ready pods/recover-thornode-daemon -n "$NAME" --timeout=5m >/dev/null 2>&1

echo "installing dependencies..."
kubectl exec -n "${NAME}" -it recover-thornode-daemon -- sh -c 'apk update && apk add aria2 pv zstd lz4'

echo "pulling snapshot..."
kubectl exec -n "${NAME}" -it recover-thornode-daemon -- aria2c \
  --split=16 --max-concurrent-downloads=16 --max-connection-per-server=16 \
  --continue --min-split-size=100M --check-certificate=true \
  --out="/root/${SNAP_FILE}" \
  "${DOWNLOAD_URLS[@]}"

echo "extracting snapshot..."
case "${FILE_EXT}" in
  tar.zst)
    kubectl exec -n "${NAME}" -it recover-thornode-daemon -- sh -c \
      "pv \"/root/${SNAP_FILE}\" | zstd -d | tar xf - -C /root/.thornode/"
    ;;
  tar.lz4)
    kubectl exec -n "${NAME}" -it recover-thornode-daemon -- sh -c \
      "pv \"/root/${SNAP_FILE}\" | lz4 -d | tar xf - -C /root/.thornode/"
    ;;
  tar)
    kubectl exec -n "${NAME}" -it recover-thornode-daemon -- sh -c \
      "pv \"/root/${SNAP_FILE}\" | tar xf - -C /root/.thornode/"
    ;;
  *)
    kubectl exec -n "${NAME}" -it recover-thornode-daemon -- sh -c \
      "pv \"/root/${SNAP_FILE}\" | tar xzf - -C /root/.thornode/"
    ;;
esac

echo "removing snapshot..."
kubectl exec -n "${NAME}" -it recover-thornode-daemon -- rm -rf "/root/${SNAP_FILE}"

echo "=> ${boldgreen}Proceeding to clean up recovery pod and restart thornode-daemon${reset}"
confirm

echo "cleaning up recover pod"
kubectl -n "${NAME}" delete pod/recover-thornode-daemon

# start thornode-daemon
kubectl scale -n "${NAME}" --replicas=1 deploy/thornode-daemon --timeout=5m
