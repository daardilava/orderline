#!/usr/bin/env bash
# Smoke test of a built image: runs the image itself (not the source code)
# against PostgreSQL and the queue, and follows one order from "received"
# to "confirmed". A pass means the image starts, reaches its dependencies,
# ships its migrations and can do real work.
#
# Usage: ./scripts/smoke-test.sh IMAGE
# Needs: DATABASE_URL, QUEUE_URL, EXPORT_BUCKET, AWS_* in the environment,
#        PostgreSQL and LocalStack on localhost.
set -euo pipefail

image="${1:?usage: smoke-test.sh IMAGE}"
env_file=$(mktemp)
trap 'docker rm -f smoke-api smoke-worker >/dev/null 2>&1 || true; rm -f "$env_file"' EXIT

for name in DATABASE_URL QUEUE_URL EXPORT_BUCKET AWS_REGION AWS_ENDPOINT_URL AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY; do
  echo "$name=${!name}" >> "$env_file"
done
run=(docker run --network host --env-file "$env_file")

step() { echo; echo "== $*"; }

step "dependencies"
"$(dirname "$0")/wait-for-localstack.sh"
"$(dirname "$0")/setup-by-hand.sh"

step "migrations shipped in the image"
"${run[@]}" --rm "$image" python scripts/migrate.py
if [[ "$(psql "$DATABASE_URL" -tAc "SELECT count(*) FROM customers")" == "0" ]]; then
  psql "$DATABASE_URL" -q -f "$(dirname "$0")/seed.sql"
fi

step "API starts and is ready"
"${run[@]}" -d --name smoke-api "$image" >/dev/null
for _ in $(seq 1 30); do
  curl -sf localhost:8000/readyz >/dev/null && break
  sleep 1
done
curl -sf localhost:8000/readyz
echo
curl -sf localhost:8000/version
echo
if [[ -n "${GITHUB_SHA:-}" ]]; then
  curl -sf localhost:8000/version | grep -q "\"git_sha\":\"$GITHUB_SHA\"" \
    || { echo "image reports a different git_sha than this commit" >&2; exit 1; }
fi

step "an order goes from received to confirmed"
delivery=$(date -u -d "+40 days" +%F)
response=$(curl -s -w '\n%{http_code}' -X POST localhost:8000/orders -H 'content-type: application/json' \
  -d "{\"customer_id\": 1, \"delivery_date\": \"$delivery\", \"lines\": [{\"sku\": \"POT-25\", \"qty\": 1}]}")
code=$(tail -n1 <<< "$response")
body=$(head -n -1 <<< "$response")
[[ "$code" == "201" ]] || { echo "POST /orders returned $code: $body" >&2; docker logs smoke-api >&2; exit 1; }
order_id=$(python3 -c "import json,sys; print(json.load(sys.stdin)['id'])" <<< "$body")
echo "order $order_id created"
"${run[@]}" -d --name smoke-worker "$image" python -m app.worker >/dev/null

for _ in $(seq 1 30); do
  status=$(curl -sf "localhost:8000/orders/$order_id" | python3 -c "import json,sys; print(json.load(sys.stdin)['status'])")
  [[ "$status" == "confirmed" ]] && { echo "order $order_id confirmed"; echo; echo "SMOKE TEST PASSED"; exit 0; }
  sleep 1
done

echo "order $order_id still '$status' after 30 s" >&2
docker logs smoke-worker >&2
exit 1
