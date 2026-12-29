#!/usr/bin/env bash
# Single-command Azure K3s environment creation (Terraform + K3s + Staging & Prod + nip.io URLs)
# Usage:
#   POSTGRES_PASSWORD='<strong-db-pass>' JWT_SECRET='<min-32-chars>' ./scripts/azure-infra-up.sh
set -euo pipefail

: "${POSTGRES_PASSWORD:?Set POSTGRES_PASSWORD in environment before running azure-infra-up.sh}"
: "${JWT_SECRET:?Set JWT_SECRET (min 32 chars) in environment before running azure-infra-up.sh}"
POSTGRES_USER="${POSTGRES_USER:-eia_user}"
SSH_KEY_PATH="${SSH_KEY_PATH:-$HOME/.ssh/id_ed25519}"

if [ "${#JWT_SECRET}" -lt 32 ]; then
  echo "ERROR: JWT_SECRET must be at least 32 characters long."
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT_DIR/infra/terraform-azure/environments/k3s"
TMP_KUBECONFIG="$(mktemp)"
trap 'rm -f "$TMP_KUBECONFIG"' EXIT

echo "=== [1/4] Terraform provisioning on Azure ==="
terraform -chdir="$TF_DIR" init -input=false
terraform -chdir="$TF_DIR" apply -auto-approve

PUBLIC_IP=$(terraform -chdir="$TF_DIR" output -raw public_ip_address)
ADMIN_USER=$(terraform -chdir="$TF_DIR" output -raw admin_username)
echo "Azure VM ready at: ${ADMIN_USER}@${PUBLIC_IP}"

echo "=== [2/4] Waiting for SSH and installing K3s ==="
for i in $(seq 1 30); do
  if ssh -i "$SSH_KEY_PATH" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 "${ADMIN_USER}@${PUBLIC_IP}" "true" 2>/dev/null; then
    break
  fi
  sleep 5
done

ssh -i "$SSH_KEY_PATH" -o StrictHostKeyChecking=accept-new "${ADMIN_USER}@${PUBLIC_IP}" bash -s <<EOF
set -euo pipefail
if [ ! -x /usr/local/bin/k3s ]; then
  curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="v1.31.4+k3s1" sh -s - server \
    --write-kubeconfig-mode 644 \
    --tls-san "${PUBLIC_IP}"
fi
sudo systemctl enable --now k3s
EOF

echo "=== [3/4] Fetching kubeconfig and creating namespaces & secrets ==="
scp -i "$SSH_KEY_PATH" -o StrictHostKeyChecking=accept-new \
  "${ADMIN_USER}@${PUBLIC_IP}:/etc/rancher/k3s/k3s.yaml" "$TMP_KUBECONFIG"
sed -i "s|127.0.0.1|${PUBLIC_IP}|g" "$TMP_KUBECONFIG"
chmod 600 "$TMP_KUBECONFIG"
export KUBECONFIG="$TMP_KUBECONFIG"

for ENV in staging prod; do
  NS="eia-smartfix-${ENV}"
  kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -
  kubectl create secret generic eia-smartfix-secrets -n "$NS" \
    --from-literal=POSTGRES_USER="$POSTGRES_USER" \
    --from-literal=POSTGRES_PASSWORD="$POSTGRES_PASSWORD" \
    --from-literal=SPRING_DATASOURCE_USERNAME="$POSTGRES_USER" \
    --from-literal=SPRING_DATASOURCE_PASSWORD="$POSTGRES_PASSWORD" \
    --from-literal=JWT_SECRET="$JWT_SECRET" \
    --dry-run=client -o yaml | kubectl apply -f -
done

echo "=== [4/4] Deploying Kustomize overlays (staging & prod) ==="
for ENV in staging prod; do
  NS="eia-smartfix-${ENV}"
  kubectl apply -k "$ROOT_DIR/infra/k8s/overlays/${ENV}"
  kubectl rollout status statefulset/postgres -n "$NS" --timeout=240s
  kubectl rollout status deployment/backend -n "$NS" --timeout=240s
  kubectl rollout status deployment/frontend -n "$NS" --timeout=120s
done

echo "=== Azure K3s environment READY ==="
echo "  Staging URL : http://staging.${PUBLIC_IP}.nip.io"
echo "  Prod URL    : http://prod.${PUBLIC_IP}.nip.io"
