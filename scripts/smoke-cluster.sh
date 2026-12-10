#!/usr/bin/env bash
# Smoke test of a deployed environment: through the Kubernetes service,
# checks readiness and version, then follows one order to "confirmed".
# Usage: ./scripts/smoke-cluster.sh test|prod
set -euo pipefail

env="${1:?usage: smoke-cluster.sh test|prod}"
port=$([[ "$env" == prod ]] && echo 8082 || echo 8081)
kubectl -n "$env" port-forward svc/orderline-api "$port:80" >/dev/null 2>&1 &
forward=$!
trap 'kill $forward 2>/dev/null || true' EXIT
base="http://localhost:$port"

for _ in $(seq 1 20); do curl -sf "$base/readyz" >/dev/null && break; sleep 1; done
echo "readyz:  $(curl -sf "$base/readyz")"
echo "version: $(curl -sf "$base/version")"

if [[ "$(kubectl -n "$env" exec deploy/postgres -- psql -U orderline -tAc 'SELECT count(*) FROM customers')" == "0" ]]; then
  kubectl -n "$env" exec -i deploy/postgres -- psql -U orderline -q < "$(dirname "$0")/seed.sql"
fi

delivery=$(date -u -d "+40 days" +%F)
response=$(curl -s -w '\n%{http_code}' -X POST "$base/orders" -H 'content-type: application/json' \
  -d "{\"customer_id\": 2, \"delivery_date\": \"$delivery\", \"lines\": [{\"sku\": \"TOM-10\", \"qty\": 3}]}")
code=$(tail -n1 <<< "$response"); body=$(head -n -1 <<< "$response")
[[ "$code" == "201" ]] || { echo "POST /orders returned $code: $body" >&2; exit 1; }
order_id=$(python3 -c "import json,sys; print(json.load(sys.stdin)['id'])" <<< "$body")

for _ in $(seq 1 30); do
  status=$(curl -sf "$base/orders/$order_id" | python3 -c "import json,sys; print(json.load(sys.stdin)['status'])")
  if [[ "$status" == "confirmed" ]]; then
    echo "order $order_id confirmed"
    echo "SMOKE TEST PASSED in $env"
    exit 0
  fi
  sleep 1
done
echo "order $order_id still '$status' in $env" >&2
kubectl -n "$env" logs deploy/orderline-worker --tail=50 >&2
exit 1
