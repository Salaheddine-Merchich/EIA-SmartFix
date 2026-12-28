#!/usr/bin/env bash
# Single-command environment teardown (IaC criterion: destroy & recreate cleanly)
# Usage: ./scripts/infra-destroy.sh <dev|staging|prod>
set -euo pipefail

ENV="${1:-dev}"
case "$ENV" in
  dev|staging|prod) ;;
  *) echo "Usage: $0 <dev|staging|prod>"; exit 1 ;;
esac

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT_DIR/infra/terraform/environments/$ENV"

echo "=== Destroying Terraform infrastructure ($ENV) ==="
terraform -chdir="$TF_DIR" init -input=false
terraform -chdir="$TF_DIR" destroy -auto-approve

echo "=== Environment '$ENV' destroyed ==="
