#!/usr/bin/env bash
# Prepares a local kind cluster to stand in for the client's two environments:
#   namespace platform  LocalStack (stands in for AWS)
#   namespace test      PostgreSQL + orderline
#   namespace prod      PostgreSQL + orderline
# Managed resources are created with the same Terraform as work item 1; prod is
# first built by hand, as the client did, and then adopted.
#
# Needs: kind cluster in the current kube context, kubectl, terraform, aws CLI.
# Optional: GHCR_USER and GHCR_TOKEN to pull the private image.
set -euo pipefail
cd "$(dirname "$0")/.."

export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_REGION=eu-central-1 AWS_DEFAULT_REGION=eu-central-1
export AWS_ENDPOINT_URL=http://localhost:4566

step() { echo; echo "== $*"; }

step "namespaces and dependencies"
for ns in platform test prod; do kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f -; done
kubectl -n platform apply -f deploy/local-deps/localstack.yaml
for ns in test prod; do kubectl -n "$ns" apply -f deploy/local-deps/postgres.yaml; done
kubectl -n platform rollout status deploy/localstack --timeout=300s
for ns in test prod; do kubectl -n "$ns" rollout status deploy/postgres --timeout=180s; done

step "reach LocalStack from this machine"
kubectl -n platform port-forward svc/localstack 4566:4566 >/tmp/localstack-port-forward.log 2>&1 &
./scripts/wait-for-localstack.sh

step "managed resources: test from scratch"
(cd infra/environments/test && terraform init -input=false >/dev/null && terraform apply -input=false -auto-approve >/dev/null)
step "managed resources: prod built by hand, then adopted"
./scripts/setup-by-hand.sh >/dev/null
./scripts/simulate-console-incident.sh
(cd infra/environments/prod && terraform init -input=false >/dev/null && terraform apply -input=false -auto-approve >/dev/null)
./scripts/check-drift.sh test >/dev/null && ./scripts/check-drift.sh prod >/dev/null && echo "no drift in test and prod"

step "secrets (values are set here, never in the chart or in git)"
for ns in test prod; do
  kubectl -n "$ns" create secret generic orderline-database \
    --from-literal=DATABASE_URL="postgresql://orderline:local-cluster-only@postgres:5432/orderline" \
    --dry-run=client -o yaml | kubectl apply -f -
  kubectl -n "$ns" create secret generic orderline-aws \
    --from-literal=AWS_ACCESS_KEY_ID=test --from-literal=AWS_SECRET_ACCESS_KEY=test \
    --dry-run=client -o yaml | kubectl apply -f -
  if [[ -n "${GHCR_TOKEN:-}" ]]; then
    kubectl -n "$ns" create secret docker-registry ghcr --docker-server=ghcr.io \
      --docker-username="${GHCR_USER:?}" --docker-password="$GHCR_TOKEN" \
      --dry-run=client -o yaml | kubectl apply -f -
  fi
done

echo; echo "cluster ready"
