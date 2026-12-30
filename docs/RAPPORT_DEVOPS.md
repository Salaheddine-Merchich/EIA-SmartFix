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

---

## 4. Preuves d'exécution et métriques mesurées (28–29 décembre 2026)

### A. Gouvernance GitHub, CI/CD & Qualité (SonarCloud)
- **Branche `main` protégée** : `protected: true`, `strict: true`, PR obligatoire, `enforce_admins: true`, **9 status checks requis**, force-push et suppression bloqués.
- **Environnement `production` protégé** : `required_reviewers: ["Salaheddine-Merchich"]`, restreint aux branches protégées (`branch_policy`).
- **3 workflows GitHub Actions verts** : `ci.yml`, `rollback.yml` (`dry_run` explicite), `security.yml` (run `52601655801`, `56s`, 0 `CRITICAL`, 0 secret).
- **SonarCloud connecté & vert** (`sonarqube-scan-action@v6`, organisation `salaheddine-merchich`) avec import réel de couverture **JaCoCo** et **Vitest `lcov.info`**.
- **Pipeline `ci.yml` live sur `main`** (merge PR #12, commit `100362c`, run **`52623608906`**) : **10/10 jobs CI/Sécurité/Sonar/Docker verts**, **`Deploy to STAGING / Recette`** réussi en réel sur **Azure K3s** via `KUBECONFIG_B64` (`1m 41s`), et **`Deploy to PRODUCTION`** en **`waiting for review`** (approbation manuelle CD-01).

### B. Tests & couverture mesurée
- **Backend** (`mvn -B verify`, incluant Testcontainers `pgvector:pg16` et ArchUnit) : **306 / 306 tests réussis** (0 échec, 0 erreur, 0 ignoré).
- **Couverture JaCoCo** (`backend/target/site/jacoco/jacoco.csv`) : **70,9 % instructions** (14 834 / 20 910), **69,0 % lignes** (3 018 / 4 375), **54,2 % branches** (987 / 1 821).
- **Frontend** (`oxlint` + `vitest` + `tsc/vite build`) : 0 erreur lint, **33 / 33 fichiers (82 tests réussis)**, build production OK.
- **Correctif `Locale.ROOT`** : `PgInterventionTextSearchAdapter.java` corrigé pour garantir le séparateur décimal `.` en SQL sur JVM locale française.
- **RAG benchmark live** (`/api/v1/ai/assist`, Ollama local) : latence moyenne **237,7 ms** (< 300 ms SLA, min 92 ms, max 1 951 ms à froid), **`Precision@3` = 16 / 20 (80 %)**.

### C. Déploiement Cloud réel sur Azure (K3s) & Rollback (CD-02)
- **Infrastructure Azure (Terraform `infra/terraform-azure/`, PR #12)** : **7 ressources `Succeeded`** dans `rg-eia-smartfix-cloud` (`spaincentral`) — VM `vm-eia-smartfix-cloud-k3s` (`Standard_D2s_v4`, 2 vCPU / 8 Go RAM, Ubuntu 24.04), IP publique statique **`158.158.77.35`**, VNet/NSG/NIC, disque OS et Storage Account privé `steiasmartfixcloh7kkyq` (`network_rules` `Deny` par défaut, `TLS1_2`, versioning activé).
- **Cluster K3s Azure** : `v1.31.4+k3s1`, kernel **`7.0.0-1027-azure`**, IP privée `10.20.1.4`, `ingress-nginx` v1.12.1 + `metrics-server`.
- **`eia-smartfix-staging` (recette)** : http://staging.158.158.77.35.nip.io — `backend 2/2`, `frontend 2/2`, `postgres 1/1` (`13` tables Flyway), `0` restart, `/healthz` `HTTP 200`, `/api/v1/equipment` `HTTP 401`.
- **`eia-smartfix-prod` (production)** : http://prod.158.158.77.35.nip.io — `backend 2/2`, `frontend 2/2`, `postgres 1/1` (`13` tables Flyway), `0` restart, `/healthz` `HTTP 200`, `/api/v1/equipment` `HTTP 401` (comptes démo verrouillés par `V20`).
- **Autoscaling HPA vérifié en réel** : sur `eia-smartfix-prod`, `backend-hpa` est passé automatiquement de **2 → 3 → 2 réplicas** selon la charge.
- **Rollback réel GitHub Actions sur Azure (`dry_run=false`, run `52621216395`)** : `kubectl rollout undo deployment/frontend -n eia-smartfix-staging` terminé en **`21,8 s`** (run total `34s`, SLA < 300 s, zéro downtime).
- *(Également validé au préalable sur cluster local `kind` v1.37.0 avec rollback en `22,8 s`.)*

### D. Alertes Prometheus + Alertmanager testées en live (3 / 3)
| Alerte | Condition | Transition observée | Alertmanager | Restauration |
|--------|-----------|---------------------|--------------|--------------|
| **`BackendDown`** | `up == 0` (`for: 1m`) | `pending` (t+30s) → **`firing`** (t+90s) | `active / critical` | `eia-backend healthy` (85s), cible `up` |
| **`PostgresDown`** | `pg_up == 0` (`for: 1m`) | `pending` (t+40s) → **`firing`** (t+100s) | `active / critical` | `eia-postgres healthy` (10s), cible `up` |
| **`HighHttpErrorRate`** | `5xx > 5%` (`for: 2m`) | `pending` (t+40s) → **`firing`** (t+160s) | `active / critical` | Cibles `3/3 up` |

### E. Limites transparentes (hors périmètre gratuit / étudiant)
- **Cloud AWS (`infra/terraform/`)** : modules et scripts prêts et validés en syntaxe CI (`fmt`/`validate`/`--syntax-check`), mais non appliqués sur AWS — remplacés par un déploiement cloud réel gratuit sur **Azure for Students** (`infra/terraform-azure/`).
- **Remote state Azure (`bootstrap/main.tf`)** : configuration Storage Account verrouillé validée (`fmt`/`validate`/Trivy OK), prête pour bascule `backend "azurerm"` ; déploiement actuel effectué avec état local.
- **IA (Ollama) & Monitoring (Prometheus/Grafana/Loki)** : exécutés sur Docker Compose local pour respecter les limites de la VM étudiante gratuite (2 vCPU / 8 Go) ; les modèles Email/Slack d'Alertmanager restent commentés (aucun SMTP/webhook configuré).
- **TLS domaine personnalisé** : les overlays `staging` et `prod` tournent en HTTP via `nip.io` (absence de nom de domaine acheté) ; `cert-manager` et `APP_COOKIE_SECURE=true` sont documentés pour activation dès ajout d'un domaine.
- **`.trivyignore` backend** : 13 CVE transitives liées à Spring Boot `3.3.5` (Tomcat 10.1 / Spring Security 6.3 / Spring Framework 6.1) temporairement documentées en attendant une migration majeure vers Spring Boot `3.5`/`4.0` ; l'image frontend est à **0 CVE critique** (`nginx-unprivileged:1.29-alpine3.23` + `brotli-libs` mis à jour).
