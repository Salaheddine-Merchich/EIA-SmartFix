# Guide DevOps — Installation, CI/CD, IaC, Cloud & Monitoring

Ce guide décrit la chaîne DevOps complète mise en place pour **EIA SmartFix**, conforme au *Cahier des charges Projet DevOps — EMSI (Décembre 2026)*.

## 1. Architecture cible de bout en bout

```mermaid
flowchart LR
    DEV["Code (GitHub)<br/>Branches protégées"] --> SEC["DevSecOps<br/>Gitleaks + Semgrep"]
    SEC --> CI["Build & Tests (CI)<br/>Maven/JaCoCo + Vitest/oxlint"]
    CI --> QA["Qualité<br/>SonarQube + ArchUnit"]
    QA --> SCA["Scan SCA / IaC<br/>Trivy FS + Hadolint + TF/K8s"]
    SCA --> IMG["Docker Build<br/>Images non-root + Trivy Image"]
    IMG --> REG["GHCR<br/>Tags sha / semver / env"]
    REG --> STG["CD Recette (Auto)<br/>K8s staging"]
    STG --> PRD["CD Production (Manuel)<br/>Approval gate + Auto-rollback"]
    PRD --> MON["Observabilité<br/>Prometheus + Grafana + Loki + Alertmanager"]
    MON -. "Boucle de retour" .-> DEV
```

## 2. Démarrage local (application + observabilité)

### Application seule (Docker Compose)

```bash
cp .env.example .env
# Renseigner POSTGRES_PASSWORD, SPRING_DATASOURCE_PASSWORD, JWT_SECRET (min 32 chars)
docker compose up -d --build
```

| Service | URL locale | Notes |
|---------|-----------|-------|
| Frontend (nginx non-root) | http://127.0.0.1:80 | Healthcheck `/healthz` |
| Backend API | http://127.0.0.1:18080 | Utilisateur `spring` (UID 10001) |
| Actuator / Prometheus | http://127.0.0.1:18081/actuator/prometheus | Port management isolé |
| PostgreSQL + pgvector | `127.0.0.1:15432` | Volume `postgres_data` |

> **Migration volume existant (`document_data`)** : le backend tourne désormais directement sous `spring` (`10001:10001`). Si un ancien volume Docker appartenait à `root`, exécuter une fois :
> `docker run --rm -v eiasmartfix_document_data:/data alpine chown -R 10001:10001 /data`

### Pile Monitoring + Logs + Alertes

```bash
# Optionnel : ajouter GRAFANA_ADMIN_PASSWORD dans .env (voir .env.monitoring.example)
docker compose -f docker-compose.yml -f docker-compose.monitoring.yml up -d
```

| Outil | URL locale | Rôle |
|-------|-----------|------|
| Prometheus | http://127.0.0.1:9090 | Collecte métriques + évaluation des 6 règles d'alerte |
| Alertmanager | http://127.0.0.1:9093 | Routage alertes (Email / Slack configurables) |
| Grafana | http://127.0.0.1:3002 | Dashboard `EIA SmartFix — DevOps & SLA Overview` |
| Loki | http://127.0.0.1:3100 | Agrégation logs Docker via Promtail |

### Tester au moins 3 alertes (exigence soutenance)

```bash
# Vérifier l'état des targets et alertes
bash scripts/test-alerts.sh status

# Alerte 1 : BackendDown (critique, for: 1m)
bash scripts/test-alerts.sh trigger-backend-down
# Attendre ~75s puis vérifier dans http://127.0.0.1:9090/alerts et Alertmanager

# Alerte 2 : PostgresDown (critique, for: 1m)
bash scripts/test-alerts.sh trigger-postgres-down

# Restaurer
bash scripts/test-alerts.sh restore

# Alerte 3 : Trafic / latence / erreurs 5xx
bash scripts/test-alerts.sh trigger-load
```

## 3. Configuration GitHub (CI/CD & branches protégées)

### Protection de branche (`main`)
Dans GitHub → **Settings → Branches → Branch protection rules** :
- Protéger `main` (et `develop` / `staging`)
- Activer **Require a pull request before merging**
- Activer **Require status checks to pass before merging** :
  - `Secret Detection (Gitleaks)`
  - `SAST (Semgrep)`
  - `Backend (Maven + Tests + JaCoCo)`
  - `Frontend (Lint + Tests + Coverage + Build)`
  - `Dependency Scan (Trivy FS)`
  - `IaC, Dockerfile & Kubernetes Validation`
  - `Docker Build, Scan & Push (backend)` / `(frontend)`
- Interdire les force-push

### Environnements GitHub (CD-01)
Dans GitHub → **Settings → Environments** :
- Créer `dev` (déploiement auto depuis `develop`)
- Créer `staging` (déploiement auto depuis `main` / `staging`)
- Créer `production` avec **Required reviewers** (validation manuelle obligatoire !)

### Secrets GitHub à configurer
| Secret | Usage | Obligatoire |
|--------|-------|-------------|
| `KUBECONFIG_B64` | Kubeconfig encodé base64 pour CD Kubernetes & rollback | Pour CD live (sinon dry-run validé) |
| `SONAR_TOKEN` | Token SonarQube / SonarCloud | Optionnel (job sauté proprement si absent) |
| `SONAR_HOST_URL` | URL serveur SonarQube | Optionnel |

## 4. Infrastructure as Code (Terraform + Ansible)

### Bootstrap état distant verrouillé (S3 + DynamoDB — IaC-05)
```bash
cd infra/terraform/bootstrap
terraform init
terraform apply -var="state_bucket_name=eia-smartfix-tfstate-<unique>"
```
Ensuite copier `backend.tf.example` → `backend.tf` et `terraform.tfvars.example` → `terraform.tfvars` dans `infra/terraform/environments/<env>/`.

### Recréation / destruction d'un environnement en une commande
```bash
# Création complète : Terraform → Inventaire → Ansible (Docker + K3s + Monitoring) → K8s
./scripts/infra-up.sh staging
# ou : make infra-up ENV=staging

# Destruction complète :
./scripts/infra-destroy.sh staging
# ou : make infra-destroy ENV=staging
```

## 5. Déploiement Kubernetes (3 environnements isolés)

```bash
# Prévisualisation sans cluster
make k8s-render
# ou : kubectl kustomize infra/k8s/overlays/prod

# Création des secrets hors du code Git (DevSecOps)
kubectl create namespace eia-smartfix-prod
kubectl create secret generic eia-smartfix-secrets -n eia-smartfix-prod \
  --from-literal=POSTGRES_USER=eia_user \
  --from-literal=POSTGRES_PASSWORD='<mot-de-passe-fort>' \
  --from-literal=SPRING_DATASOURCE_USERNAME=eia_user \
  --from-literal=SPRING_DATASOURCE_PASSWORD='<mot-de-passe-fort>' \
  --from-literal=JWT_SECRET='<min-32-chars>'

# Application de l'overlay + monitoring
kubectl apply -k infra/k8s/overlays/prod
kubectl apply -f infra/monitoring/k8s/servicemonitor.yaml
```

## 6. Procédure de Rollback (< 5 minutes — CD-02)

1. **Via GitHub Actions** : Onglet *Actions* → **Rollback Deployment (CD-02)** → choisir `environment`, `service` (`all`/`backend`/`frontend`) et `revision` optionnelle.
2. **Via CLI** :
   ```bash
   ./scripts/rollback.sh prod all
   # ou revenir à une révision précise :
   kubectl rollout history deployment/backend -n eia-smartfix-prod
   ./scripts/rollback.sh prod backend 2
   ```
3. **Rollback automatique** : si un déploiement `deploy-dev`, `deploy-staging` ou `deploy-production` échoue au `rollout status`, le pipeline exécute automatiquement `kubectl rollout undo`.

## 7. Sécurité DevSecOps

- **Code** : Gitleaks (détection de secrets sur tout l'historique Git) + Semgrep SAST (Java, TS, React, OWASP Top 10)
- **Build** : Trivy FS (dépendances & misconfigs) + Trivy Image (**échec bloquant sur CVE `CRITICAL`**) + Hadolint
- **Conteneurs** : images multi-stage Alpine, **utilisateurs non-root** (`spring:10001`, `nginx:101`), aucun secret embarqué, `HEALTHCHECK` actif
- **Exécution K8s** : `PodSecurity: restricted`, `readOnlyRootFilesystem: true`, `capabilities.drop: ["ALL"]`, `ServiceAccount` dédié + RBAC moindre privilège, `NetworkPolicy` default-deny, Ingress **TLS** (cert-manager), port management `/actuator` bloqué à l'extérieur
