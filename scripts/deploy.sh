#!/usr/bin/env bash
# Deploys one image digest to one environment with Helm, and checks the result.
#   - migrations run first (Helm hook); if they fail, nothing changes
#   - new pods must pass their readiness check before old ones stop
#   - --atomic: if the release does not become healthy, Helm rolls it back
#
# Usage: ./scripts/deploy.sh test|prod sha256:...
set -euo pipefail
cd "$(dirname "$0")/.."

env="${1:?usage: deploy.sh test|prod DIGEST}"
digest="${2:?usage: deploy.sh test|prod DIGEST}"
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || { echo "not a digest: $digest" >&2; exit 1; }

helm upgrade --install orderline deploy/helm/orderline \
  --namespace "$env" \
  --values "deploy/environments/$env.yaml" \
  --set image.digest="$digest" \
  --atomic --wait --timeout 5m

echo
echo "== running images in $env"
for component in api worker; do
  running=$(kubectl -n "$env" get deploy "orderline-$component" -o jsonpath='{.spec.template.spec.containers[0].image}')
  echo "$component: $running"
  [[ "$running" == *"@$digest" ]] || { echo "$component runs a different image" >&2; exit 1; }
done
helm -n "$env" history orderline --max 3
