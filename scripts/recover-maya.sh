#!/usr/bin/env bash
set -e

source ./scripts/core.sh

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --no-confirm)
      export TC_NO_CONFIRM=1
      shift
      ;;
    --timeout)
      RECOVERY_TIMEOUT_SECONDS="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1"
      echo "Usage: $0 [--no-confirm] [--timeout <seconds>]"
      exit 1
      ;;
  esac
done

# Maximum time the recovery Job is allowed to run (download + extract).
# A full snapshot over a slow link or onto a slow disk easily exceeds six
# hours, so default to 24h and let the operator override it.
RECOVERY_TIMEOUT_SECONDS="${RECOVERY_TIMEOUT_SECONDS:-86400}"
if ! [[ $RECOVERY_TIMEOUT_SECONDS =~ ^[1-9][0-9]*$ ]]; then
  die "Invalid timeout: '$RECOVERY_TIMEOUT_SECONDS' (expected seconds, e.g. 86400)"
fi
# Give the client some grace on top of the Job deadline, so a Job killed by
# activeDeadlineSeconds is reported as a real failure instead of a
# client-side timeout.
WAIT_TIMEOUT_SECONDS=$((RECOVERY_TIMEOUT_SECONDS + 300))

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

if [ -n "${TC_NO_CONFIRM:-}" ]; then
  PREFIX="pruned"
  echo "=> Using snapshot type: $PREFIX (non-interactive mode)"
else
  echo "=> Select snapshot type"
  menu pruned pruned full
  PREFIX=$MENU_SELECTED
fi

echo "=> Fetching available snapshots"
if [ "$PREFIX" = "pruned" ]; then
  BASE_URL="$BASE_URL_R2"
  HEIGHTS=$(curl -fsSL "${BASE_URL_R2}/${PREFIX}/index.txt" | grep -oE '[0-9]+' | sort -nr | head -n 5)
else
  BASE_URL="$BASE_URL_S3"
  HEIGHTS=$(curl -s "${LISTING_URL_S3}/?delimiter=%2F&prefix=${PREFIX}/" | grep -oP "(?<=<Prefix>${PREFIX}/)\d+" | sort -nr | head -n 5)
fi

if [ -z "$HEIGHTS" ]; then
  die "No snapshot heights found for ${PREFIX}"
fi

# Get latest height (first in sorted list)
LATEST_HEIGHT=$(echo "$HEIGHTS" | head -n 1)

if [ -n "${TC_NO_CONFIRM:-}" ]; then
  HEIGHT="$LATEST_HEIGHT"
  echo "=> Using latest snapshot height: $HEIGHT (non-interactive mode)"
else
  echo "=> Select snapshot height"
  # shellcheck disable=SC2086
  menu "$LATEST_HEIGHT" $HEIGHTS
  HEIGHT=$MENU_SELECTED
fi

SNAPSHOT_URL="${BASE_URL}/${PREFIX}/${HEIGHT}/${HEIGHT}.tar.gz"
echo "=> Using snapshot: $PREFIX / $HEIGHT"

# Verify snapshot exists before stopping mayanode
echo "=> Verifying snapshot exists..."
if ! curl -fsSL --head "$SNAPSHOT_URL" >/dev/null 2>&1; then
  die "Snapshot not found: $SNAPSHOT_URL"
fi
echo "   Snapshot verified"

# Stop mayanode
echo "Stopping mayanode..."
kubectl scale -n "$NAME" --replicas=0 deploy/mayanode --timeout=5m
kubectl wait --for=delete pods -l app.kubernetes.io/name=mayanode -n "$NAME" --timeout=5m || true

# Ensure mayanode is restarted on exit (success or interruption)
# Trap is set AFTER stopping mayanode to avoid restarting a node that was never stopped
RECOVERY_FAILED=0
restart_mayanode() {
  if [ "$RECOVERY_FAILED" -eq 1 ]; then
    # Starting on a half-extracted data directory only produces a crash loop
    # ("failed to initialize database: file missing"), so leave it stopped.
    echo "Leaving mayanode stopped: the data directory may be incomplete."
    echo "Once the recovery job is sorted out, start it again with:"
    echo "  kubectl scale -n $NAME --replicas=1 deploy/mayanode"
    return
  fi
  echo "Restarting mayanode..."
  kubectl scale -n "$NAME" --replicas=1 deploy/mayanode --timeout=5m || true
}
trap restart_mayanode EXIT

# Delete existing job if present (avoids immutable field error)
echo "Cleaning up any existing recovery job..."
kubectl delete job recover-mayanode -n "$NAME" --ignore-not-found=true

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
  # Keep a failed Job (and its logs) around long enough to be inspected
  ttlSecondsAfterFinished: 3600
  activeDeadlineSeconds: ${RECOVERY_TIMEOUT_SECONDS}
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: recover
        image: amazonlinux:2.0.20260120.1
        command:
          - /bin/bash
          - -c
          - |
            set -e

            # Restore backup on failure
            cleanup() {
              if [ -d /root/.mayanode/data.bak ]; then
                echo "Restoring data from backup..."
                rm -rf /root/.mayanode/data
                mv /root/.mayanode/data.bak /root/.mayanode/data
              fi
            }
            trap cleanup ERR

            echo "Installing dependencies..."
            amazon-linux-extras enable epel
            yum install -y epel-release
            yum install -y awscli pv tar gzip aria2 pigz

            echo "Checking available disk space..."
            AVAILABLE_GB=\$(df -BG /root | tail -1 | awk '{print \$4}' | tr -d 'G')
            REQUIRED_GB=250
            if [ "\$AVAILABLE_GB" -lt "\$REQUIRED_GB" ]; then
              echo "❌ Insufficient disk space: \${AVAILABLE_GB}GB available, \${REQUIRED_GB}GB required"
              exit 1
            fi
            echo "   Disk space OK: \${AVAILABLE_GB}GB available"

            echo "Backing up existing data directory..."
            rm -rf /root/.mayanode/data.bak
            if [ -d /root/.mayanode/data ]; then
              mv /root/.mayanode/data /root/.mayanode/data.bak
            fi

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

            echo "Removing backup..."
            rm -rf /root/.mayanode/data.bak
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

# Wait for pod to be ready and stream logs
echo "Waiting for recovery pod to start..."
kubectl wait --for=condition=ready pod -l job-name=recover-mayanode -n "$NAME" --timeout=5m

echo "Streaming recovery job logs..."
kubectl logs -f job/recover-mayanode -n "$NAME" &
LOGS_PID=$!

# Poll the Job conditions instead of `kubectl wait`: a multi-hour watch can be
# dropped by the API server or a load balancer and report a bogus timeout, and
# `--for=condition=complete` never returns early when the Job actually fails.
job_condition() {
  kubectl get job recover-mayanode -n "$NAME" \
    -o "jsonpath={.status.conditions[?(@.type=='$1')].status}" 2>/dev/null || true
}

wait_for_job() {
  local deadline=$((SECONDS + WAIT_TIMEOUT_SECONDS))
  while [ "$SECONDS" -lt "$deadline" ]; do
    if [ "$(job_condition Complete)" = "True" ]; then
      return 0
    fi
    if [ "$(job_condition Failed)" = "True" ]; then
      return 1
    fi
    sleep 15
  done
  echo "Timed out after ${WAIT_TIMEOUT_SECONDS}s waiting for the recovery job."
  return 1
}

echo "Waiting for the recovery job to complete (deadline: ${RECOVERY_TIMEOUT_SECONDS}s)..."
if ! wait_for_job; then
  kill $LOGS_PID 2>/dev/null || true
  RECOVERY_FAILED=1
  echo "❌ Recovery job did not complete. Check logs with: kubectl logs -n $NAME job/recover-mayanode"
  echo "   The job is left in place so it can be inspected. Remove it with:"
  echo "     kubectl delete job recover-mayanode -n $NAME"
  echo "   If it ran out of time, re-run with a longer deadline:"
  echo "     ./scripts/recover-maya.sh --timeout $((RECOVERY_TIMEOUT_SECONDS * 2))"
  exit 1
fi
kill $LOGS_PID 2>/dev/null || true

echo "Cleaning up recovery job..."
kubectl delete job recover-mayanode -n "$NAME"

echo "✅ Recovery complete and mayanode restarted"
