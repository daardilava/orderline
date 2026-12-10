#!/usr/bin/env bash
# How the client's environment was created: by hand, one command at a time.
# Kept as a record of the starting point. Work item 1 replaces it with Terraform.
#
# Usage (local): AWS_ENDPOINT_URL=http://localhost:4566 ./scripts/setup-by-hand.sh
set -euo pipefail

: "${AWS_REGION:=eu-central-1}"
endpoint=()
if [[ -n "${AWS_ENDPOINT_URL:-}" ]]; then
  endpoint=(--endpoint-url "$AWS_ENDPOINT_URL")
fi

aws "${endpoint[@]}" --region "$AWS_REGION" sqs create-queue --queue-name orderline-jobs \
  --attributes VisibilityTimeout=30
aws "${endpoint[@]}" --region "$AWS_REGION" s3api create-bucket --bucket orderline-exports \
  --create-bucket-configuration LocationConstraint="$AWS_REGION"

echo "queue and bucket created"
