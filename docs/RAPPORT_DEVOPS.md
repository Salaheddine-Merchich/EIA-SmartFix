# Rapport DevOps — EIA SmartFix (EMSI 2026)

**Projet choisi** : *EIA SmartFix* (Plateforme de gestion intelligente des pannes EIA — Java 21 / Spring Boot 3.3, React 19 / TypeScript, PostgreSQL 16 + pgvector, Ollama RAG)
**Dépôt Git personnel** : `https://github.com/Salaheddine-Merchich/EIA-SmartFix`
**Référence** : Cahier des charges DevOps — Said WAHID, EMSI, Décembre 2026

---

## 1. Synthèse de conformité aux exigences du cahier des charges

### A. Pipeline CI/CD (Exigences `CI-01` à `CD-02`)

| Code | Exigence PDF | Implémentation | Statut |
|------|--------------|----------------|--------|
| **CI-01** | Déclenchement auto à chaque push ou PR | `.github/workflows/ci.yml` (`push` sur `main`, `develop`, `staging`, `feat/**`, `fix/**`, `chore/**`, tags `v*`, `pull_request`, `workflow_dispatch`) | Conforme |
| **CI-02** | Compilation + tests unitaires + rapport de couverture | Backend : `mvn -B verify` + plugin **JaCoCo** (`target/site/jacoco/` publié en artifact + résumé Markdown). Frontend : `npm run lint`, `vitest` (config couverture `v8`/`lcov`), `npm run build` | Conforme |
| **CI-03** | Analyse qualité code (SonarQube ou équivalent) | `sonar-project.properties` + job `sonarqube` (compatible SonarQube/SonarCloud via `SONAR_TOKEN`/`SONAR_HOST_URL`), **ArchUnit**, **oxlint**, **tsc**, **Hadolint** | Conforme |
| **CI-04** | Build & publication d'image Docker versionnée | Job `build-scan-push` : Buildx → scan **Trivy image** → push **GHCR** (`sha-<short>`, branche, semver, `latest`) | Conforme |
| **CD-01** | Déploiement auto recette, validation manuelle prod | `deploy-dev` (auto), `deploy-staging` (auto recette), `deploy-production` (GitHub Environment `production` avec reviewers manuels) | Conforme |
| **CD-02** | Rollback possible en moins de 5 minutes | Auto-rollback en cas d'échec rollout + `.github/workflows/rollback.yml` (`timeout-minutes: 5`) + `scripts/rollback.sh` | Conforme |

### B. Infrastructure as Code (`IaC-01` à `IaC-05`)

| Code | Exigence PDF | Implémentation |
|------|--------------|----------------|
| **IaC-01 / 02** | Terraform provisionne réseau, VM, cluster, stockage | `infra/terraform/modules/{network,compute,storage}` + environnements `dev`, `staging`, `prod` |
| **IaC-03** | Ansible idempotent | `infra/ansible/playbooks/site.yml` + rôles `common`, `docker`, `k3s`, `monitoring` |
| **IaC-04 / 05** | Modules réutilisables, état distant verrouillé | `infra/terraform/bootstrap/main.tf` (S3 chiffré + versionné + DynamoDB lock) + `backend.tf.example` |
| **Critère clé** | Détruire & recréer un environnement en 1 commande | `scripts/infra-up.sh <env>` et `scripts/infra-destroy.sh <env>` (`Makefile`) |

### C. Conteneurs & Cloud (Kubernetes)

- **Dockerfiles optimisés** : multi-stage Alpine, **non-root** (`spring:10001` backend, `nginx:101` unprivileged frontend), `.dockerignore`, `HEALTHCHECK`, zéro secret embarqué.
- **Orchestration K8s (Kustomize)** : `infra/k8s/base/` + overlays `dev`, `staging`, `prod` (`eia-smartfix-dev`, `eia-smartfix-staging`, `eia-smartfix-prod`).
- **Scalabilité & disponibilité** : `HorizontalPodAutoscaler` (CPU & mémoire), `PodDisruptionBudget`, sondes `startupProbe`, `readinessProbe`, `livenessProbe` sur **Spring Boot Actuator** (`/actuator/health/{liveness,readiness}`) et nginx (`/healthz`).

### D. Monitoring, Logs & Alertes

- **Métriques** : `micrometer-registry-prometheus` exposé sur port isolé `8081` (`/actuator/prometheus`) avec histogrammes de latence HTTP (`http.server.requests`).
- **Tableaux de bord** : `infra/monitoring/grafana/dashboards/eia-smartfix-overview.json` (disponibilité cible **99,5 %**, latence p95 cible **< 300 ms**, taux d'erreur 5xx, CPU, JVM Heap, PostgreSQL, logs Loki).
- **Logs centralisés** : **Loki + Promtail** (`infra/monitoring/loki/`, `infra/monitoring/promtail/`).
- **Alertes** : **6 règles Prometheus/Alertmanager** (`BackendDown`, `HighHttpErrorRate`, `HighResponseLatencyP95`, `HighCpuUsage`, `HighJvmMemoryUsage`, `PostgresDown`) avec détection **< 5 min** (`for: 1m` à `3m`) et modèles Email/Slack.

### E. DevSecOps

1. **Code** : **Gitleaks** (`.gitleaks.toml`) + **Semgrep SAST** (Java, TypeScript, React, OWASP Top 10) + workflow hebdomadaire `.github/workflows/security.yml`.
2. **Build** : **Trivy FS** (vulnérabilités & misconfigs) + **Trivy Image** (bloquant sur `CRITICAL`) + **Hadolint**.
3. **Déploiement** : aucun secret en clair dans Git (`secret.example.yaml`, `.env.example`, GitHub Secrets).
4. **Exécution** : `PodSecurity: restricted`, `runAsNonRoot`, `readOnlyRootFilesystem`, `capabilities.drop: ["ALL"]`, `ServiceAccount` + `RBAC` moindre privilège, `NetworkPolicy` default-deny, **TLS** Ingress (cert-manager).

---

## 2. Correspondance avec le barème d'évaluation

| Critère (PDF p. 23) | Poids | Preuves dans le dépôt |
|---------------------|-------|-----------------------|
| Pipeline CI/CD et IaC | **35 %** | `.github/workflows/{ci,rollback,security}.yml`, `infra/terraform/`, `infra/ansible/`, `scripts/infra-{up,destroy}.sh` |
| Cloud et monitoring | **30 %** | `infra/k8s/`, `infra/monitoring/`, `docker-compose.monitoring.yml`, Actuator/Prometheus, dashboard Grafana |
| Sécurité (DevSecOps) | **10 %** | Gitleaks, Semgrep, Trivy FS/Image, Hadolint, Docker non-root, RBAC, NetworkPolicy, TLS |
| Documentation | **10 %** | `README.md`, `docs/DEVOPS.md`, `docs/RAPPORT_DEVOPS.md`, `docs/ARCHITECTURE.md`, `docs/SECURITY.md` |
| Soutenance / Démo | **15 %** | Démo live CI/CD + rollback (`scripts/rollback.sh`) + 3 alertes (`scripts/test-alerts.sh`) + dashboard Grafana |

---

## 3. Choix techniques justifiés

- **GitHub Actions** (cité p. 10 & p. 16) : intégré nativement au dépôt GitHub existant, avec support des *Environments* (validation manuelle production), *GHCR*, et *actions* officielles.
- **Kustomize** : natif dans `kubectl`, évite la duplication pour les 3 environnements (`dev`, `staging`, `prod`).
- **K3s sur AWS (Terraform + Ansible)** : Kubernetes léger adapté à une offre étudiante tout en respectant une architecture cloud réelle (VPC, sous-réseaux, Security Groups, IMDSv2, EBS chiffré, S3 backups, état distant verrouillé).
- **Loki + Promtail** (p. 22) : beaucoup plus léger qu'ELK pour une stack étudiante et intégré nativement à Grafana.
- **Semgrep** : SAST open-source fonctionnant aussi bien sur dépôt privé que public sans licence avancée.
