#!/usr/bin/env bash
# Recreates finding F1 on the local emulator: during an incident someone raised
# the production queue's visibility timeout from 30 s to 120 s in the console.
# Used to practise detecting and adopting a manual change.
set -euo pipefail

: "${AWS_REGION:=eu-central-1}"
endpoint=()
[[ -n "${AWS_ENDPOINT_URL:-}" ]] && endpoint=(--endpoint-url "$AWS_ENDPOINT_URL")

queue_url=$(aws "${endpoint[@]}" --region "$AWS_REGION" sqs get-queue-url \
  --queue-name orderline-jobs --query QueueUrl --output text)
aws "${endpoint[@]}" --region "$AWS_REGION" sqs set-queue-attributes \
  --queue-url "$queue_url" --attributes VisibilityTimeout=120

echo "visibility timeout of orderline-jobs set to 120 s by hand"
