#!/usr/bin/env bash

set -euo pipefail

TARGET_DIRECTORY="RADIXDB"
RADIXDLT_LEDGER_S3_BUCKET="babylon-mainnet-ledger-backups"
RADIXDLT_LEDGER_S3_BUCKET_REGION="eu-west-1"
RADIXDLT_NODE_FETCH_LEDGER_IF_MISSING=1

if [ -z "${RADIXDLT_NODE_FETCH_LEDGER_IF_MISSING}" ]; then
    echo "Environment variable RADIXDLT_NODE_FETCH_LEDGER_IF_MISSING is not set. Not fetching ledger."
    exit 0
fi

if [ -z "$(ls -A $TARGET_DIRECTORY/executed_genesis)" ]; then
    echo "Directory $TARGET_DIRECTORY is empty. Proceeding with download."
else
    echo "Directory $TARGET_DIRECTORY is not empty. Not fetching ledger."
    exit 0
fi

aws s3 sync "s3://$RADIXDLT_LEDGER_S3_BUCKET" "$TARGET_DIRECTORY" --region "$RADIXDLT_LEDGER_S3_BUCKET_REGION"

echo "Download completed"

