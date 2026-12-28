#!/usr/bin/env bash
# Single-command environment creation (IaC criterion: recreate complete env in 1 command)
# Usage: ./scripts/infra-up.sh <dev|staging|prod>
set -euo pipefail

ENV="${1:-dev}"
case "$ENV" in
  dev|staging|prod) ;;
  *) echo "Usage: $0 <dev|staging|prod>"; exit 1 ;;
esac

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT_DIR/infra/terraform/environments/$ENV"
ANSIBLE_DIR="$ROOT_DIR/infra/ansible"
K8S_OVERLAY="$ROOT_DIR/infra/k8s/overlays/$ENV"

echo "=== [1/4] Terraform provisioning ($ENV) ==="
terraform -chdir="$TF_DIR" init -input=false
terraform -chdir="$TF_DIR" apply -auto-approve

echo "=== [2/4] Updating Ansible inventory from Terraform outputs ==="
NODE_IPS=$(terraform -chdir="$TF_DIR" output -json node_public_ips | jq -r '.[]')
INVENTORY="$ANSIBLE_DIR/inventory/hosts.ini"
{
  echo "[k3s_server]"
  FIRST=1
  IDX=1
  for ip in $NODE_IPS; do
    if [ "$FIRST" -eq 1 ]; then
      echo "eia-node-${IDX} ansible_host=${ip} ansible_user=ubuntu"
      FIRST=0
    fi
    IDX=$((IDX + 1))
  done
  echo ""
  echo "[k3s_agents]"
  IDX=1
  for ip in $NODE_IPS; do
    if [ "$IDX" -gt 1 ]; then
      echo "eia-node-${IDX} ansible_host=${ip} ansible_user=ubuntu"
    fi
    IDX=$((IDX + 1))
  done
  echo ""
  echo "[k3s_cluster:children]"
  echo "k3s_server"
  echo "k3s_agents"
} > "$INVENTORY"

echo "=== [3/4] Ansible configuration (Docker + K3s + Monitoring) ==="
ansible-playbook -i "$INVENTORY" "$ANSIBLE_DIR/playbooks/site.yml"

echo "=== [4/4] Kubernetes deployment ($ENV) ==="
kubectl apply -k "$K8S_OVERLAY"
kubectl apply -f "$ROOT_DIR/infra/monitoring/k8s/servicemonitor.yaml" || true
kubectl rollout status deployment/backend -n "eia-smartfix-$ENV" --timeout=180s
kubectl rollout status deployment/frontend -n "eia-smartfix-$ENV" --timeout=180s

echo "=== Environment '$ENV' is READY ==="
