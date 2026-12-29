#!/usr/bin/env bash
# Single-command environment creation (IaC criterion: recreate complete env in 1 command)
# Usage:
#   POSTGRES_PASSWORD='<strong-db-pass>' JWT_SECRET='<min-32-chars>' ./scripts/infra-up.sh <dev|staging|prod>
# Optional env vars:
#   POSTGRES_USER (default: eia_user)
#   SSH_USER      (default: ubuntu)
#   SSH_KEY_PATH  (default: ~/.ssh/id_ed25519)
set -euo pipefail

ENV="${1:-dev}"
case "$ENV" in
  dev|staging|prod) ;;
  *) echo "Usage: $0 <dev|staging|prod>"; exit 1 ;;
esac

: "${POSTGRES_PASSWORD:?Set POSTGRES_PASSWORD in environment before running infra-up.sh}"
: "${JWT_SECRET:?Set JWT_SECRET (min 32 chars) in environment before running infra-up.sh}"
POSTGRES_USER="${POSTGRES_USER:-eia_user}"
SSH_USER="${SSH_USER:-ubuntu}"
SSH_KEY_PATH="${SSH_KEY_PATH:-$HOME/.ssh/id_ed25519}"
NAMESPACE="eia-smartfix-$ENV"

if [ "${#JWT_SECRET}" -lt 32 ]; then
  echo "ERROR: JWT_SECRET must be at least 32 characters long."
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT_DIR/infra/terraform/environments/$ENV"
ANSIBLE_DIR="$ROOT_DIR/infra/ansible"
K8S_OVERLAY="$ROOT_DIR/infra/k8s/overlays/$ENV"
TMP_KUBECONFIG="$(mktemp)"
trap 'rm -f "$TMP_KUBECONFIG"' EXIT

echo "=== [1/5] Terraform provisioning ($ENV) ==="
terraform -chdir="$TF_DIR" init -input=false
terraform -chdir="$TF_DIR" apply -auto-approve

echo "=== [2/5] Updating Ansible inventory from Terraform outputs ==="
NODE_IPS=$(terraform -chdir="$TF_DIR" output -json node_public_ips | jq -r '.[]')
SERVER_IP=$(printf '%s\n' "$NODE_IPS" | head -n 1)
if [ -z "$SERVER_IP" ]; then
  echo "ERROR: No node_public_ips returned by Terraform."
  exit 1
fi

INVENTORY="$ANSIBLE_DIR/inventory/hosts.ini"
{
  echo "[k3s_server]"
  echo "eia-node-1 ansible_host=${SERVER_IP} ansible_user=${SSH_USER} ansible_ssh_private_key_file=${SSH_KEY_PATH}"
  echo ""
  echo "[k3s_agents]"
  IDX=1
  for ip in $NODE_IPS; do
    if [ "$IDX" -gt 1 ]; then
      echo "eia-node-${IDX} ansible_host=${ip} ansible_user=${SSH_USER} ansible_ssh_private_key_file=${SSH_KEY_PATH}"
    fi
    IDX=$((IDX + 1))
  done
  echo ""
  echo "[k3s_cluster:children]"
  echo "k3s_server"
  echo "k3s_agents"
} > "$INVENTORY"

echo "=== [3/5] Ansible configuration (Docker + K3s server/agents + Monitoring) ==="
ansible-playbook -i "$INVENTORY" "$ANSIBLE_DIR/playbooks/site.yml"

echo "=== [4/5] Fetching K3s kubeconfig and creating Kubernetes secrets ==="
scp -i "$SSH_KEY_PATH" -o StrictHostKeyChecking=accept-new \
  "${SSH_USER}@${SERVER_IP}:/etc/rancher/k3s/k3s.yaml" "$TMP_KUBECONFIG"
sed -i "s|127.0.0.1|${SERVER_IP}|g" "$TMP_KUBECONFIG"
chmod 600 "$TMP_KUBECONFIG"
export KUBECONFIG="$TMP_KUBECONFIG"

kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret generic eia-smartfix-secrets -n "$NAMESPACE" \
  --from-literal=POSTGRES_USER="$POSTGRES_USER" \
  --from-literal=POSTGRES_PASSWORD="$POSTGRES_PASSWORD" \
  --from-literal=SPRING_DATASOURCE_USERNAME="$POSTGRES_USER" \
  --from-literal=SPRING_DATASOURCE_PASSWORD="$POSTGRES_PASSWORD" \
  --from-literal=JWT_SECRET="$JWT_SECRET" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "=== [5/5] Kubernetes deployment ($ENV) ==="
kubectl apply -k "$K8S_OVERLAY"
kubectl apply -f "$ROOT_DIR/infra/monitoring/k8s/servicemonitor.yaml" || true
kubectl rollout status statefulset/postgres -n "$NAMESPACE" --timeout=180s
kubectl rollout status deployment/backend -n "$NAMESPACE" --timeout=180s
kubectl rollout status deployment/frontend -n "$NAMESPACE" --timeout=180s

echo "=== Environment '$ENV' is READY ==="
