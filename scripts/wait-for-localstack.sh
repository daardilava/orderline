#!/usr/bin/env bash
# Waits until LocalStack answers, up to 60 seconds.
set -euo pipefail
url="${AWS_ENDPOINT_URL:-http://localhost:4566}/_localstack/health"
for _ in $(seq 1 30); do
  curl -sf "$url" >/dev/null && exit 0
  sleep 2
done
echo "LocalStack did not start" >&2
exit 1
