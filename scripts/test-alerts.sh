#!/usr/bin/env bash
# Helper to verify Prometheus alerting rules live (requirement: >= 3 tested alerts)
# Run while docker-compose.yml + docker-compose.monitoring.yml are UP.
set -euo pipefail

PROM_URL="${PROM_URL:-http://127.0.0.1:9090}"
ACTION="${1:-status}"

case "$ACTION" in
  status)
    echo "=== Active Prometheus Targets ==="
    curl -s "$PROM_URL/api/v1/targets" | python3 -c "import sys,json; d=json.load(sys.stdin); [print(t['labels'].get('job'), t['health']) for t in d['data']['activeTargets']]"
    echo ""
    echo "=== Active / Pending Alerts ==="
    curl -s "$PROM_URL/api/v1/alerts" | python3 -c "import sys,json; d=json.load(sys.stdin); [print(a['labels']['alertname'], a['state'], a['annotations'].get('summary','')) for a in d['data']['alerts']] or print('No firing/pending alerts')"
    ;;
  trigger-backend-down)
    echo "Stopping backend to trigger BackendDown alert (wait ~75s)..."
    docker stop eia-backend
    echo "Verify: $0 status  |  Restore: docker start eia-backend"
    ;;
  trigger-postgres-down)
    echo "Stopping postgres to trigger PostgresDown alert (wait ~75s)..."
    docker stop eia-postgres
    echo "Verify: $0 status  |  Restore: docker start eia-postgres"
    ;;
  trigger-load)
    echo "Generating 500 requests against backend health/API to observe latency & RPS in Grafana..."
    for i in $(seq 1 500); do
      curl -s -o /dev/null http://127.0.0.1:18080/api/v1/equipment || true
    done
    echo "Done. Check Grafana (http://127.0.0.1:3002) and Prometheus alerts."
    ;;
  restore)
    docker start eia-postgres eia-backend || true
    echo "Restored postgres and backend."
    ;;
  *)
    echo "Usage: $0 <status|trigger-backend-down|trigger-postgres-down|trigger-load|restore>"
    exit 1
    ;;
esac
