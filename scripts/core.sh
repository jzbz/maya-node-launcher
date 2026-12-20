#!/usr/bin/env bash

source ./scripts/menu.sh
source ./scripts/votes.sh

# reset=$(tput sgr0)              # normal text
reset=$'\e[0m'             # (works better sometimes)
bold=$(tput bold)          # make colors bold/bright
red="$bold$(tput setaf 1)" # bright red text
green=$(tput setaf 2)      # dim green text
boldgreen="$bold$green"    # bright green text
fawn=$(tput setaf 3)       # dark yellow text
yellow="$bold$fawn"        # bright yellow text
boldyellow="$bold$yellow"  # bright yellow text
# darkblue=$(tput setaf 4)        # dim blue text
# blue="$bold$darkblue"           # bright blue text
# purple=$(tput setaf 5)          # magenta text
# magenta="$purple"               # magenta text
# pink="$bold$purple"             # bright magenta text
# darkcyan=$(tput setaf 6)        # dim cyan text
# cyan="$bold$darkcyan"           # bright cyan text
# gray=$(tput setaf 7)            # dim white text
# darkgray="$bold"$(tput setaf 0) # bold black = dark gray text
# white="$bold$gray"              # bright white text

warn() {
  echo >&2 "$boldyellow:: $*$reset"
}

die() {
  echo >&2 "$red:: $*$reset"
  exit 1
}

confirm() {
  if [ -z "${TC_NO_CONFIRM:-}" ]; then
    echo -n "$boldyellow:: Are you sure? Confirm [y/n]: $reset" && read -r ans && [ "${ans:-N}" != y ] && exit
  fi
  echo
}

get_node_net() {
  if [ "$NET" != "" ]; then
    if [ "$NET" != "mainnet" ] && [ "$NET" != "testnet" ] && [ "$NET" != "stagenet" ]; then
      die "Error NET variable=$NET. NET variable should be either 'mainnet', 'testnet', or 'stagenet'."
    fi
    return
  fi
  echo "=> Select net"
  menu mainnet mainnet testnet stagenet
  NET=$MENU_SELECTED
  echo
}

get_node_type() {
  [ "$TYPE" != "" ] && return
  echo "=> Select MAYANode type"
  menu validator genesis validator fullnode daemons
  TYPE=$MENU_SELECTED
  echo
}

get_node_name() {
  [ "$NAME" != "" ] && return
  case $NET in
    "mainnet")
      NAME=mayanode
      ;;
    "stagenet")
      NAME=mayanode-stagenet
      ;;
    "testnet")
      NAME=mayanode-testnet
      ;;
  esac
  read -r -p "=> Enter MAYANode name [$NAME]: " name
  NAME=${name:-$NAME}
  echo
}

get_discord_channel() {
  [ "$DISCORD_CHANNEL" != "" ] && unset DISCORD_CHANNEL
  echo "=> Select MAYANode relay channel: "
  menu mainnet mainnet devops stagenet
  DISCORD_CHANNEL=$MENU_SELECTED
  echo
}

get_discord_message() {
  [ "$DISCORD_MESSAGE" != "" ] && unset DISCORD_MESSAGE
  read -r -p "=> Enter MAYANode relay messge: " discord_message
  DISCORD_MESSAGE=${discord_message:-$DISCORD_MESSAGE}
  echo
}

get_mimir_key() {
  [ "$MIMIR_KEY" != "" ] && unset MIMIR_KEY
  read -r -p "=> Enter MAYANode Mimir key: " mimir_key
  MIMIR_KEY=${mimir_key:-$MIMIR_KEY}
  echo
}

get_mimir_value() {
  [ "$MIMIR_VALUE" != "" ] && unset MIMIR_VALUE
  read -r -p "=> Enter MAYANode Mimir value: " mimir_value
  MIMIR_VALUE=${mimir_value:-$MIMIR_VALUE}
  echo
}

get_node_address() {
  [ "$NODE_ADDRESS" != "" ] && unset NODE_ADDRESS
  read -r -p "=> Enter MAYANode address to ban: " node_address
  NODE_ADDRESS=${node_address:-$NODE_ADDRESS}
  echo
}

get_txids() {
  if [[ -z ${TXIDS} ]]; then
    echo "=> Enter the TXID(s) to observe (comma separated):"
    read -r TXIDS
  fi
  echo
}

get_node_info() {
  get_node_net
  get_node_type
  get_node_name
}

get_node_info_short() {
  [ "$NAME" = "" ] && get_node_net
  get_node_name
}

get_node_service() {
  [ "$SERVICE" != "" ] && return
  echo "=> Select MAYANode service"
  menu mayanode mayanode bifrost midgard gateway thornode-daemon binance-daemon cardano-daemon decred-daemon dogecoin-daemon gaia-daemon kuji-daemon avalanche-daemon arbitrum-daemon dash-daemon ethereum-daemon bitcoin-daemon litecoin-daemon bitcoin-cash-daemon midgard-timescaledb radix-daemon zcash-daemon zebra-daemon
  SERVICE=$MENU_SELECTED
  echo
}

create_namespace() {
  if ! kubectl get ns "$NAME" >/dev/null 2>&1; then
    echo "=> Creating MAYANode Namespace"
    kubectl create ns "$NAME"
    echo
  fi
}

node_exists() {
  kubectl get -n "$NAME" deploy/mayanode >/dev/null 2>&1
}

snapshot_available() {
  kubectl get crd volumesnapshots.snapshot.storage.k8s.io >/dev/null 2>&1
}

make_snapshot() {
  local pvc
  local service
  local snapshot
  service=$1
  snapshot=$1

  if [[ -n $SNAPSHOT_SUFFIX ]]; then
    snapshot=$snapshot-$SNAPSHOT_SUFFIX
  fi

  if [ "$service" == "midgard" ]; then
    pvc="data-midgard-timescaledb-0"
  else
    pvc=$service
  fi
  if ! kubectl -n "$NAME" get pvc "$pvc" >/dev/null 2>&1; then
    warn "Volume $pvc not found"
    echo
    exit 0
  fi

  echo
  echo "=> Snapshotting service $boldgreen$service$reset of a MAYANode named $boldgreen$NAME$reset"
  if [ -z "$TC_NO_CONFIRM" ]; then
    echo -n "$boldyellow:: Are you sure? Confirm [y/n]: $reset" && read -r ans && [ "${ans:-N}" != y ] && return
  fi
  echo

  if kubectl -n "$NAME" get volumesnapshot "$snapshot" >/dev/null 2>&1; then
    echo "Existing snapshot $boldgreen$snapshot$reset exists, ${boldyellow}continuing will overwrite${reset}"
    confirm
    kubectl -n "$NAME" delete volumesnapshot "$snapshot" >/dev/null 2>&1 || true
  fi

  cat <<EOF | kubectl -n "$NAME" apply -f -
    apiVersion: snapshot.storage.k8s.io/v1
    kind: VolumeSnapshot
    metadata:
      name: $snapshot
    spec:
      source:
        persistentVolumeClaimName: $pvc
EOF
  echo
  echo "=> Waiting for $boldgreen$service$reset snapshot $boldyellow$snapshot$reset to be ready to use (can take up to an hour depending on service and provider)"
  until kubectl -n "$NAME" get volumesnapshot "$snapshot" -o yaml | grep "readyToUse: true" >/dev/null 2>&1; do sleep 10; done
  echo "Snapshot $boldyellow$snapshot$reset for $boldgreen$service$reset created"
  echo
}

make_backup() {
  local service
  local spec
  service=$1

  if [ "$service" = "bifrost" ]; then
    spec="
    {
      \"apiVersion\": \"v1\",
      \"spec\": {
        \"containers\": [
          {
            \"command\": [
              \"sh\",
              \"-c\",
              \"sleep 300\"
            ],
            \"name\": \"$service\",
            \"image\": \"busybox:1.33\",
            \"volumeMounts\": [
              {\"mountPath\": \"/root/.mayanode\", \"name\": \"data\", \"subPath\": \"mayanode\"},
              {\"mountPath\": \"/var/data/bifrost\", \"name\": \"data\", \"subPath\": \"data\"}
            ]
          }
        ],
        \"volumes\": [{\"name\": \"data\", \"persistentVolumeClaim\": {\"claimName\": \"$service\"}}]
      }
    }"
  else
    spec="
    {
      \"apiVersion\": \"v1\",
      \"spec\": {
        \"containers\": [
          {
            \"command\": [
              \"sh\",
              \"-c\",
              \"sleep 300\"
            ],
            \"name\": \"$service\",
            \"image\": \"busybox:1.33\",
            \"volumeMounts\": [{\"mountPath\": \"/root\", \"name\":\"data\"}]
          }
        ],
        \"volumes\": [{\"name\": \"data\", \"persistentVolumeClaim\": {\"claimName\": \"$service\"}}]
      }
    }"

  fi

  echo
  echo "=> Backing up service $boldgreen$service$reset from MAYANode in $boldgreen$NAME$reset"
  confirm

  local pod
  pod="deploy/$service"
  if (kubectl get pod -n "$NAME" -l "app.kubernetes.io/name=$service" 2>&1 | grep "No resources found") >/dev/null 2>&1; then
    kubectl run -n "$NAME" "backup-$service" --restart=Never --image="busybox:1.33" --overrides="$spec"
    kubectl wait --for=condition=ready pods "backup-$service" -n "$NAME" --timeout=5m >/dev/null 2>&1
    pod="pod/backup-$service"
  fi

  local seconds
  local day
  seconds=$(date +%s)
  day=$(date +%Y-%m-%d)
  mkdir -p "backups/$NAME/$service/$day"
  if [ "$service" = "bifrost" ]; then
    kubectl exec -it -n "$NAME" "$pod" -c "$service" -- sh -c "cd /root/.mayanode && tar cfz \"$service-$seconds.tar.gz\" localstate-*.json"
  else
    kubectl exec -it -n "$NAME" "$pod" -c "$service" -- sh -c "cd /root/.mayanode && tar cfz \"$service-$seconds.tar.gz\" config/"
  fi
  kubectl exec -n "$NAME" "$pod" -c "$service" -- sh -c "cd /root/.mayanode && tar cfz - \"$service-$seconds.tar.gz\"" | tar xfz - -C "$PWD/backups/$NAME/$service/$day"

  if (kubectl get pod -n "$NAME" -l "app.kubernetes.io/name=$service" 2>&1 | grep "No resources found") >/dev/null 2>&1; then
    kubectl delete pod --now=true -n "$NAME" "backup-$service"
  fi

  echo "Backup available in path ./backups/$NAME/$service/$day"
}

get_mayanode_image() {
  [ -z "$EXTRA_ARGS" ] && die "Cannot determine mayanode image"
  # shellcheck disable=SC2086
  helm template ./mayanode-stack $EXTRA_ARGS 2>&1 | grep 'image:.*mayachain/mayanode' | head -n1 | awk '{print $2}'
}

create_mnemonic() {
  local mnemonic
  local image
  # Do nothing if mnemonic already exists.
  kubectl -n "$NAME" get secrets/mayanode-mnemonic >/dev/null 2>&1 && return
  image=$(get_mayanode_image)
  echo "=> Generating MAYANode Mnemonic phrase using image $image"
  kubectl -n "$NAME" run mnemonic --image="$image" --restart=Never --command -- /bin/sh -c 'tail -F /dev/null'
  kubectl wait --for=condition=ready pods mnemonic -n "$NAME" --timeout=5m >/dev/null 2>&1
  mnemonic=$(kubectl exec -n "$NAME" -it mnemonic -- generate | grep MASTER_MNEMONIC | cut -d '=' -f 2 | tr -d '\r')
  [ "$mnemonic" = "" ] && die "Mnemonic generation failed. Please try again."
  kubectl -n "$NAME" create secret generic mayanode-mnemonic --from-literal=mnemonic="$mnemonic"
  kubectl -n "$NAME" delete pod --now=true mnemonic
  echo
}

create_password() {
  [ "$NET" = "testnet" ] && return
  local pwd
  local pwdconf
  if ! kubectl get -n "$NAME" secrets/mayanode-password >/dev/null 2>&1; then
    echo "=> Creating MAYANode Password"
    read -r -s -p "Enter password: " pwd
    echo
    read -r -s -p "Confirm password: " pwdconf
    echo
    [ "$pwd" != "$pwdconf" ] && die "Passwords mismatch"
    kubectl -n "$NAME" create secret generic mayanode-password --from-literal=password="$pwd"
    echo
  fi
}

display_mnemonic() {
  kubectl get -n "$NAME" secrets/mayanode-mnemonic --template="{{.data.mnemonic}}" | base64 --decode
  echo
}

display_pods() {
  kubectl get -n "$NAME" pods
}

display_password() {
  kubectl get -n "$NAME" secrets/mayanode-password --template="{{.data.password}}" | base64 --decode
}

display_status() {
  APP=mayanode
  if [ "$TYPE" = "validator" ] || [ "$TYPE" = "genesis" ]; then
    APP=bifrost
  fi

  local initialized
  initialized=$(kubectl get pod -n "$NAME" -l app.kubernetes.io/name=$APP -o 'jsonpath={..status.conditions[?(@.type=="Initialized")].status}')
  if [ "$initialized" = "True" ]; then
    local output
    output=$(kubectl exec -it -n "$NAME" deploy/$APP -c $APP -- /kube-scripts/status.sh | tee /dev/tty)
    NODE_ADDRESS=$(awk '$1 ~ /ADDRESS/ {match($2, /[a-z0-9]+/); print substr($2, RSTART, RLENGTH)}' <<<"$output")

    if grep -E "^STATUS\s+Active" <<<"$output" >/dev/null; then
      echo -e "\n=> Detected ${red}active$reset validator MAYANode on $boldgreen$NET$reset named $boldgreen$NAME$reset"

      # prompt for missing mimir votes if mainnet
      # if [ "$NET" = "mainnet" ]; then
      #   echo "=> Checking for missing mimir votes..."

      #   # all reminder votes the node is missing
      #   local missing_votes
      #   missing_votes=$(kubectl exec -it -n "$NAME" deploy/mayanode -c mayanode -- curl -s http://localhost:1317/mayachain/mimir/nodes_all |
      #     jq -r "[$VOTE_REMINDERS] - [.mimirs[] | select(.signer==\"$NODE_ADDRESS\") | .key] | .[]")

      #   if [ -n "$missing_votes" ]; then
      #     echo
      #     echo "$red=> Please vote for the following unvoted mimir values:$reset"
      #     echo "$missing_votes"
      #   fi
      # fi

      # prompt for bifrost keyshare backup
      # if [ "$TC_BACKUP" = "true" ]; then
      #   make_backup bifrost
      # fi
    fi

  else
    echo "MAYANode pod is not currently running, status is unavailable"
  fi
  return
}

deploy_genesis() {
  local args
  [ "$NET" = "mainnet" ] && args="--set global.passwordSecret=mayanode-password"
  [ "$NET" = "stagenet" ] && args="--set global.passwordSecret=mayanode-password"
  # shellcheck disable=SC2086
  helm diff upgrade -C 3 --install "$NAME" ./mayanode-stack -n "$NAME" \
    $args $EXTRA_ARGS \
    --set global.mnemonicSecret=mayanode-mnemonic \
    --set global.net="$NET" \
    --set mayanode.type="genesis"
  echo -e "=> Changes for a $boldgreen$TYPE$reset MAYANode on $boldgreen$NET$reset named $boldgreen$NAME$reset"
  confirm
  # shellcheck disable=SC2086
  helm upgrade --install "$NAME" ./mayanode-stack -n "$NAME" \
    --create-namespace $args $EXTRA_ARGS \
    --set global.mnemonicSecret=mayanode-mnemonic \
    --set global.net="$NET" \
    --set mayanode.type="genesis"

  echo -e "=> Restarting gateway for a $boldgreen$TYPE$reset MAYANode on $boldgreen$NET$reset named $boldgreen$NAME$reset"
  confirm
  kubectl -n "$NAME" rollout restart deploy gateway
}

deploy_validator() {
  local args
  [ "$NET" = "mainnet" ] && args="--set global.passwordSecret=mayanode-password"
  [ "$NET" = "stagenet" ] && args="--set global.passwordSecret=mayanode-password"
  # shellcheck disable=SC2086
  helm diff upgrade -C 3 --install "$NAME" ./mayanode-stack -n "$NAME" \
    $args $EXTRA_ARGS \
    --set global.mnemonicSecret=mayanode-mnemonic \
    --set global.net="$NET" \
    --set mayanode.type="validator"
  echo -e "=> Changes for a $boldgreen$TYPE$reset MAYANode on $boldgreen$NET$reset named $boldgreen$NAME$reset"
  confirm
  # shellcheck disable=SC2086
  helm upgrade --install "$NAME" ./mayanode-stack -n "$NAME" \
    --create-namespace $args $EXTRA_ARGS \
    --set global.mnemonicSecret=mayanode-mnemonic \
    --set global.net="$NET" \
    --set mayanode.type="validator"

  [ "$TYPE" = "daemons" ] && return

  echo -e "=> Restarting gateway for a $boldgreen$TYPE$reset MAYANode on $boldgreen$NET$reset named $boldgreen$NAME$reset"
  confirm
  kubectl -n "$NAME" rollout restart deploy gateway
}

deploy_fullnode() {
  # shellcheck disable=SC2086
  helm diff upgrade -C 3 --install "$NAME" ./mayanode-stack -n "$NAME" \
    $args $EXTRA_ARGS \
    --set global.mnemonicSecret=mayanode-mnemonic \
    --set global.net="$NET" \
    --set midgard.enabled=true,bifrost.enabled=false,binance-daemon.enabled=false \
    --set bitcoin-daemon.enabled=false,bitcoin-cash-daemon.enabled=false \
    --set litecoin-daemon.enabled=false,ethereum-daemon.enabled=false \
    --set dogecoin-daemon.enabled=false,gaia-daemon.enabled=false \
    --set thornode-daemon.enabled=false,kuji-daemon.enabled=false \
    --set dash-daemon.enabled=false,arbitrum-daemon.enabled=false \
    --set avalanche-daemon.enabled=false,cardano-daemon.enabled=false \
    --set radix-daemon.enabled=false,zcash-daemon.enabled=false,zebra-daemon.enabled=false,decred-daemon.enabled=false \
    --set mayanode.type="fullnode",gateway.validator=false,gateway.midgard=true,gateway.rpc.limited=false,gateway.api=true
  echo -e "=> Changes for a $boldgreen$TYPE$reset MAYANode on $boldgreen$NET$reset named $boldgreen$NAME$reset"
  confirm
  # shellcheck disable=SC2086
  helm upgrade --install "$NAME" ./mayanode-stack -n "$NAME" \
    --create-namespace $EXTRA_ARGS \
    --set global.mnemonicSecret=mayanode-mnemonic \
    --set global.net="$NET" \
    --set midgard.enabled=true,bifrost.enabled=false,binance-daemon.enabled=false \
    --set bitcoin-daemon.enabled=false,bitcoin-cash-daemon.enabled=false \
    --set litecoin-daemon.enabled=false,ethereum-daemon.enabled=false \
    --set dogecoin-daemon.enabled=false,gaia-daemon.enabled=false \
    --set thornode-daemon.enabled=false,kuji-daemon.enabled=false \
    --set dash-daemon.enabled=false,arbitrum-daemon.enabled=false \
    --set avalanche-daemon.enabled=false,cardano-daemon.enabled=false \
    --set radix-daemon.enabled=false,zcash-daemon.enabled=false,zebra-daemon.enabled=false,decred-daemon.enabled=false \
    --set mayanode.type="fullnode",gateway.validator=false,gateway.midgard=true,gateway.rpc.limited=false,gateway.api=true

  echo -e "=> Restarting gateway for a $boldgreen$TYPE$reset MAYANode on $boldgreen$NET$reset named $boldgreen$NAME$reset"
  confirm
  kubectl -n "$NAME" rollout restart deploy gateway
}
