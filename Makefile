.PHONY: help ci-local up down monitoring-up monitoring-down k8s-render infra-up infra-destroy rollback test-alerts

ENV ?= dev

help:
	@echo "EIA SmartFix — DevOps commands"
	@echo "  make ci-local         Run backend tests (JaCoCo) + frontend lint/test/build"
	@echo "  make up               Start local app stack (Docker Compose)"
	@echo "  make down             Stop local app stack"
	@echo "  make monitoring-up    Start app + Prometheus + Grafana + Alertmanager + Loki"
	@echo "  make monitoring-down  Stop app + monitoring stack"
	@echo "  make k8s-render       Render and verify Kustomize overlays (dev/staging/prod)"
	@echo "  make infra-up ENV=dev Create full cloud env in 1 command (Terraform+Ansible+K8s)"
	@echo "  make infra-destroy ENV=dev  Destroy cloud env in 1 command"
	@echo "  make rollback ENV=staging   Roll back Kubernetes deployment (< 5 min)"
	@echo "  make test-alerts      Inspect active Prometheus targets & alerts"

ci-local:
	cd backend && mvn -B verify
	cd frontend && npm run lint && npm test && npm run build

up:
	docker compose up -d --build

down:
	docker compose down

monitoring-up:
	docker compose -f docker-compose.yml -f docker-compose.monitoring.yml up -d

monitoring-down:
	docker compose -f docker-compose.yml -f docker-compose.monitoring.yml down

k8s-render:
	kubectl kustomize infra/k8s/overlays/dev > /dev/null && echo "dev OK"
	kubectl kustomize infra/k8s/overlays/staging > /dev/null && echo "staging OK"
	kubectl kustomize infra/k8s/overlays/prod > /dev/null && echo "prod OK"

infra-up:
	bash scripts/infra-up.sh $(ENV)

infra-destroy:
	bash scripts/infra-destroy.sh $(ENV)

rollback:
	bash scripts/rollback.sh $(ENV)

test-alerts:
	bash scripts/test-alerts.sh status
