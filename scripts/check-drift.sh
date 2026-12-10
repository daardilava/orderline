#!/usr/bin/env bash
# Compares what is deployed with the Terraform definition of one environment.
#   exit 0  no difference
#   exit 2  differences found: read the plan before applying anything
#   exit 1  error
# Usage: ./scripts/check-drift.sh test|prod
set -euo pipefail

env="${1:?usage: check-drift.sh test|prod}"
cd "$(dirname "$0")/../infra/environments/$env"

terraform init -input=false -no-color >/dev/null
set +e
terraform plan -input=false -no-color -detailed-exitcode -lock=false
code=$?
set -e

case $code in
  0) echo "no drift in $env" ;;
  2) echo "DRIFT in $env: compare the plan above with docs/environments.md before changing anything" ;;
  *) echo "plan failed for $env" ;;
esac
exit $code
