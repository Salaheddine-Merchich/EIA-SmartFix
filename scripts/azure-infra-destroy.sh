#!/usr/bin/env bash
# Single-command Azure teardown (IaC criterion: destroy & recreate cleanly)
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT_DIR/infra/terraform-azure/environments/k3s"

echo "=== Destroying Azure Terraform infrastructure ==="
terraform -chdir="$TF_DIR" init -input=false
terraform -chdir="$TF_DIR" destroy -auto-approve
echo "=== Azure environment destroyed ==="
