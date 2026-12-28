#!/usr/bin/env bash
# Fast Kubernetes rollback script (CD-02: SLA < 5 minutes)
# Usage: ./scripts/rollback.sh <dev|staging|prod> [all|backend|frontend] [revision]
set -euo pipefail

ENV="${1:-staging}"
SERVICE="${2:-all}"
REVISION="${3:-}"

case "$ENV" in
  dev|staging|prod) NAMESPACE="eia-smartfix-$ENV" ;;
  *) echo "Usage: $0 <dev|staging|prod> [all|backend|frontend] [revision]"; exit 1 ;;
esac

START_TS=$(date +%s)

if [ "$SERVICE" = "all" ]; then
  SERVICES="backend frontend"
else
  SERVICES="$SERVICE"
fi

for svc in $SERVICES; do
  echo "=== Rolling back deployment/$svc in namespace $NAMESPACE ==="
  if [ -n "$REVISION" ]; then
    kubectl rollout undo "deployment/$svc" -n "$NAMESPACE" --to-revision="$REVISION"
  else
    kubectl rollout undo "deployment/$svc" -n "$NAMESPACE"
  fi
  kubectl rollout status "deployment/$svc" -n "$NAMESPACE" --timeout=180s
done

ELAPSED=$(( $(date +%s) - START_TS ))
echo "=== Rollback completed in ${ELAPSED}s (SLA < 300s) ==="
kubectl get deployments,pods -n "$NAMESPACE"
