# Baykar DevOps Case: Local K8s Deployment

Production-style deployment of a MERN CRUD application and Python ETL script to a local Kubernetes cluster (minikube) using Terraform.

## Architecture Overview

```
┌──────────────────────────────────────────────────────────┐
│           nginx Ingress Controller                        │
│   (minikube addons enable ingress)                       │
│                                                          │
│   GET / → React Frontend                                │
│   GET /record, /api, /healthcheck → Express Backend    │
└──────────────────────────────────────────────────────────┘
                ↓                            ↓
         ┌──────────────┐            ┌─────────────────┐
         │   Frontend   │            │   Backend       │
         │   (React)    │            │   (Express)     │
         │   Port 3000  │            │   Port 5050     │
         │ 2x Replicas  │            │   2x Replicas   │
         │  Deployment  │            │   Deployment    │
         └──────────────┘            └─────────────────┘
                                             ↓
                                    ┌──────────────────┐
                                    │    MongoDB       │
                                    │   Port 27017     │
                                    │  1x Deployment   │
                                    │  PersistentVol   │
                                    └──────────────────┘

ETL CronJob: Scheduled every hour (0 * * * *)
  ├─ Runs in Kubernetes Pod
  ├─ Fetches from GitHub API
  └─ Alerts on failure via webhook (Discord/Slack)
```

## Screenshots

### Cloud (GKE, real public IPs — see Phase 2 below)

**API Status — fetched live by the browser from the backend's own LoadBalancer IP:**

![Cloud API Status](screenshots/cloud-healthcheck.png)

**Record List — CRUD data rendered live from self-hosted MongoDB, no port-forward or workaround needed:**

![Cloud Record List](screenshots/cloud-record-list.png)

### Local (minikube, Phase 1)

**Frontend — API Status page (served via nginx Ingress on minikube):**

![Frontend](screenshots/frontend.png)

**Record List — CRUD data rendered live from MongoDB:**

![Record List](screenshots/record-list.png)

**Create Record form:**

![Create Record](screenshots/create-record.png)

**Cluster state (`kubectl get all,pvc,cronjob`):**

```
$ cat screenshots/kubectl-state.txt
```

## Acceptance Criteria (Brief)

✅ MERN App:
- [x] MongoDB connected
- [x] All endpoints working (GET, POST, PATCH, DELETE)
- [x] All pages functional (React client loads)

✅ Python ETL:
- [x] Runs every 1 hour via K8s CronJob
- [x] Alert on failure via webhook

## Deployment Steps

### Prerequisites

```bash
# Install required tools
brew install minikube kubectl terraform

# Verify versions
minikube version
kubectl version --client
terraform version
```

### 1. Start minikube

```bash
minikube start --driver=docker
eval $(minikube docker-env)
minikube addons enable ingress
```

### 2. Build Docker images into minikube

```bash
cd terraform/local

# Build images directly into minikube's Docker daemon
docker build -t mern-backend ../../mern-project/server -f ../../mern-project/server/Dockerfile
docker build -t mern-client ../../mern-project/client -f ../../mern-project/client/Dockerfile
docker build -t etl-script ../../python-project -f ../../python-project/Dockerfile

# Verify images
docker images | grep -E "mern|etl"
```

### 3. Deploy with Terraform

```bash
cd terraform/local

# Initialize Terraform
terraform init

# Review plan
terraform plan

# Apply configuration
terraform apply

# Verify resources
kubectl get all
kubectl get pvc
kubectl get ingress
```

### 4. Access the application

```bash
# Get Ingress IP
INGRESS_IP=$(minikube ip)

# Access from browser or curl
curl http://$INGRESS_IP/              # Frontend
curl http://$INGRESS_IP/record        # CRUD API
curl http://$INGRESS_IP/healthcheck   # Health check
```

### 5. Test CRUD operations

```bash
# Create
curl -X POST http://$INGRESS_IP/record \
  -H "Content-Type: application/json" \
  -d '{"name":"Alice","position":"Engineer","level":"Senior"}'

# Read all
curl http://$INGRESS_IP/record

# Read one (replace ID)
curl http://$INGRESS_IP/record/<id>

# Update
curl -X PATCH http://$INGRESS_IP/record/<id> \
  -H "Content-Type: application/json" \
  -d '{"name":"Bob","position":"Manager","level":"Lead"}'

# Delete
curl -X DELETE http://$INGRESS_IP/record/<id>
```

### 6. Test ETL CronJob

```bash
# Manually trigger one execution
kubectl create job --from=cronjob/etl-cronjob manual-etl-test

# View logs
kubectl logs job/manual-etl-test
kubectl logs -f job/manual-etl-test

# Check CronJob schedule
kubectl get cronjob etl-cronjob
kubectl describe cronjob etl-cronjob

# Test webhook alert (force failure temporarily)
# 1. Edit ETL.py to return non-zero exit code
# 2. Trigger job manually
# 3. Webhook should POST to Discord/Slack
```

### 7. Run smoke tests

```bash
./scripts/smoke-test.sh

# Optional: provide custom Ingress IP
./scripts/smoke-test.sh 192.168.1.100
```

## Key Technical Decisions

| Decision | Rationale |
|----------|-----------|
| **minikube** (not kind) | Local development, no cloud costs, simpler setup |
| **Terraform** (not Helm) | Explicit resource control, no templating abstraction |
| **imagePullPolicy: Never** | Images built into minikube daemon, faster iteration |
| **PersistentVolumeClaim** (not StatefulSet) | Single Mongo replica sufficient, simpler for local |
| **nginx Ingress** | Standard K8s ingress, single entrypoint routing |
| **Webhook alerting** | Minimal infra, no Prometheus/Loki/Grafana stack |
| **CronJob** (not external scheduler) | Native Kubernetes, built-in retry + history |

## Challenges & Solutions

### Challenge 1: MongoDB Authentication in Docker Compose
**Problem**: docker-compose tried to authenticate with root credentials, but connection string didn't include auth.
**Solution**: Disabled auth with `--noauth` flag for local development (`mongod --noauth`). Production would use proper auth.

### Challenge 2: Image Pull Policy in minikube
**Problem**: Kubernetes tried to pull images from registry, but they were built locally.
**Solution**: Set `imagePullPolicy: Never` in Deployments, reference images by name (e.g., `mern-backend`).

### Challenge 3: Multi-Stage Frontend Build
**Problem**: React build output needs to be served; container bloat if final image includes build dependencies.
**Solution**: Multi-stage Dockerfile: stage 1 runs `npm run build`, stage 2 copies build output and serves with `serve`.

### Challenge 4: Dependencies Between Services
**Problem**: Backend depends on Mongo being ready; frontend depends on backend.
**Solution**: Used K8s liveness/readiness probes; Terraform `depends_on` for deployment order.

### Challenge 5: Persistent Data Across Pod Restarts
**Problem**: MongoDB data lost if pod restarted.
**Solution**: PersistentVolumeClaim mounts `/data/db` in Mongo container; data survives pod lifecycle.

### Challenge 6: Wiring the ETL Failure Alert Into the Container
**Problem**: `alert-webhook.sh` existed as a standalone script, but nothing in the ETL container actually called it on failure — the CronJob just ran `python ETL.py` directly.
**Solution**: Added `python-project/entrypoint.sh` as the container's `CMD`: it runs `ETL.py`, captures stdout/stderr and exit code, and on non-zero exit calls `alert-webhook.sh` with the job name, status, and last ~1.5KB of logs. `WEBHOOK_URL` is injected via a Terraform variable into the CronJob's pod env. Also hit a shebang bug — `alert-webhook.sh` was `#!/bin/bash`, but the `python:3.11-alpine` base image has no bash, only `sh`; switched to `#!/bin/sh` since the script has no bashisms.

**Verified end-to-end**: deliberately broke `ETL.py` (pointed it at a 404 endpoint with `raise_for_status()`), rebuilt the image, ran `kubectl create job --from=cronjob/etl-cronjob`, and confirmed the pod's traceback was captured and POSTed as a Discord-formatted embed to a test webhook (via [webhook.site](https://webhook.site)) — request landed with correct job name, timestamp, and log excerpt. As an unplanned bonus, the real hourly-scheduled CronJob run also fired during this window and triggered the same alert automatically, proving the path end-to-end without a manual trigger. Reverted `ETL.py` and rebuilt the image afterward to confirm the success path stays silent (no alert on exit 0).

## Monitoring & Logs

### View pod logs
```bash
# Backend logs
kubectl logs -f deployment/backend

# Frontend logs
kubectl logs -f deployment/frontend

# MongoDB logs
kubectl logs -f deployment/mongo

# CronJob logs
kubectl logs -f job/etl-cronjob-<job-id>
```

### Port-forward for local testing
```bash
# Access backend directly
kubectl port-forward svc/backend 5050:5050

# Access Mongo directly
kubectl port-forward svc/mongo 27017:27017

# Then: curl localhost:5050/healthcheck
```

### Check resource usage
```bash
kubectl top nodes
kubectl top pods
```

## Phase 2: Cloud Deployment (GCP) + CI/CD

The brief asks for deployment to a real cloud environment plus an automated build/test/deploy pipeline. Phase 1 above satisfies the app-level acceptance criteria locally; this phase satisfies the brief's cloud, CI/CD, scaling, and monitoring requirements. Full rationale: `_plans/02_cloud-cicd-implementation.md`, `docs/adr/0001-phase2-cloud-architecture.md`, `docs/adr/0002-self-hosted-mongo-on-gke.md`.

### Architecture

```
GitHub Actions (ci.yml)          GitHub Actions (deploy.yml)
  build backend/frontend/etl  →    workflow_dispatch only
  push to Artifact Registry        terraform apply terraform/k8s-gcp
  (auth: Workload Identity          → GKE Autopilot cluster
   Federation, keyless)             → frontend + backend as LoadBalancer
                                       Services, each own external IP
                                       (GCE Ingress didn't provision on
                                       this GKE version — see ADR-0003)
                                     → HPA: backend + frontend
                                       (min 1 / max 3 / 70% CPU)
                                     → Webhook secret pulled from GCP
                                       Secret Manager at apply time
                                            ↓
                                     MongoDB (self-hosted Deployment
                                     + PVC inside the GKE cluster —
                                     Atlas was tried first, see ADR-0002)
```

### Terraform layout

| Directory | Purpose |
|---|---|
| `terraform/local/` | minikube path, unchanged from Phase 1 |
| `terraform/modules/mern-app/` | Backend/Frontend Deployment+Service, Ingress, ETL CronJob, HPA — shared by local and cloud so definitions can't drift apart |
| `terraform/infra-gcp/` | Cloud resources: GKE Autopilot, Artifact Registry, Workload Identity Federation, Secret Manager (webhook URL) |
| `terraform/k8s-gcp/` | Calls `modules/mern-app` with cloud values (Artifact Registry images, LoadBalancer Services instead of Ingress, Secret Manager-sourced webhook env) + self-hosted `mongo.tf` |

### One-time cloud setup (manual, infrequent)

```bash
cd terraform/infra-gcp
cp terraform.tfvars.example terraform.tfvars   # fill in GCP project ID, github_repo, webhook URL
terraform init
terraform plan
terraform apply
terraform output   # copy artifact_registry_repo_url, secret IDs, WIF provider, SA email
```

Copy the outputs into the repo's GitHub Actions **Variables** (Settings → Secrets and variables → Actions → Variables): `GCP_WIF_PROVIDER`, `GCP_SERVICE_ACCOUNT`, `GCP_PROJECT_ID`, `GCP_REGION`, `ARTIFACT_REGISTRY_REPO`, `GKE_CLUSTER_NAME`.

### CI/CD pipeline

- **`.github/workflows/ci.yml`** — on every push to `main`: builds the backend, frontend, and ETL images. Since the stub app ships with no unit tests (Phase 1 decision: stub logic stays unmodified), a failed `docker build` *is* the test gate. On success, pushes all three images to Artifact Registry via keyless Workload Identity Federation.
- **`.github/workflows/deploy.yml`** — **manually triggered only** (`workflow_dispatch`), not on every push. It runs `terraform apply` against `terraform/k8s-gcp`, waits for the frontend and backend `LoadBalancer` Services to each get an external IP (GCE Ingress didn't provision on this GKE version — see `docs/adr/0003-loadbalancer-services-not-ingress.md`), then runs `scripts/smoke-test.sh` against both as a post-deploy gate. This is a deliberate cost-control decision, not a missing automation: GKE Autopilot bills continuously, and the brief's requirement is that the pipeline *automate* build/test/deploy — it doesn't mandate that every push triggers a live cloud deploy. The pipeline still automates the deploy step fully; it's just invoked deliberately rather than on every commit.

### Scaling

Backend and frontend each carry a `HorizontalPodAutoscaler` (min 1, max 3 replicas, target 70% CPU) via `terraform/modules/mern-app/hpa.tf`, satisfying the brief's requirement that the orchestration tool manage scaling — not just deployment. GKE Autopilot supports the CPU `resource` metric natively; locally this needs `minikube addons enable metrics-server`.

```bash
kubectl get hpa
```

### Monitoring

GKE Autopilot enables Cloud Monitoring and Cloud Logging by default — no extra Terraform or installed stack needed. This satisfies the brief's monitoring requirement (separate from the alerting requirement, already covered by the webhook). See the Cloud Monitoring dashboard screenshot below.

### Secrets

The alert webhook URL is provisioned into **GCP Secret Manager** by `terraform/infra-gcp`, then read at `terraform/k8s-gcp` apply time via a `google_secret_manager_secret_version` data source — never re-entered as a plaintext cloud tfvar. MongoDB is self-hosted inside the cluster (Atlas was tried first — see `docs/adr/0002-self-hosted-mongo-on-gke.md`), so its connection string is just the in-cluster DNS name `mongodb://mongo:27017`, not a secret.

## Verification Checklist

### Phase 1 (local) — done
- [x] `docker-compose up` → CRUD works, Mongo connected, frontend loads
- [x] `minikube start` → cluster ready
- [x] `minikube addons enable ingress` → ingress controller running
- [x] Images built: `docker images | grep -E "mern|etl"`
- [x] `terraform init` → provider initialized
- [x] `terraform plan` → no errors
- [x] `terraform apply` → resources created
- [x] `kubectl get all` → pods running, services created
- [x] Ingress IP reachable → `curl http://$(minikube ip)/`
- [x] CRUD works end-to-end via Ingress
- [x] CronJob scheduled → `kubectl get cronjob`
- [x] Manual CronJob trigger works → `kubectl create job --from=cronjob/etl-cronjob test-run`
- [x] Webhook alert fires on failure (verified via webhook.site, see Challenge 6)
- [x] Smoke tests pass → `./scripts/smoke-test.sh`

### Phase 2 (cloud) — live on GCP
- [x] `terraform -chdir=terraform/infra-gcp apply` → GKE, Artifact Registry, Secret Manager, WIF provisioned
- [x] Push to `main` → `ci.yml` builds and pushes all 3 images
- [x] Manually trigger `deploy.yml` → `k8s-gcp` applies, frontend + backend LoadBalancer Services each get an external IP
- [x] CRUD works end-to-end via those two IPs (verified in a real browser, not just curl — see ADR-0004)
- [x] `kubectl get hpa` → backend + frontend HPAs active, reporting real CPU utilization
- [x] ETL CronJob success + forced-failure webhook test (Secret-Manager-sourced URL) both pass — alert POST confirmed via webhook.site request log
- [x] `scripts/smoke-test.sh <frontend-ip> <backend-ip>` → all 7 checks pass (both manually and inside `deploy.yml`'s own post-deploy gate)
- [x] Screenshots captured (live app)
- [ ] Cloud Monitoring dashboard screenshot
- [ ] `terraform destroy` on both `k8s-gcp` and `infra-gcp` → clean teardown, no orphaned billing (do this after submission review, or once you're done demoing)

## Cleanup

```bash
# Local
terraform -chdir=terraform/local destroy
minikube stop
minikube delete

# Cloud (stop billing between sessions)
terraform -chdir=terraform/k8s-gcp destroy
terraform -chdir=terraform/infra-gcp destroy
```

## Project Structure

```
.
├── README.md                       # This file
├── CLAUDE.md                       # Claude Code instructions
├── docker-compose.yml              # Local sanity check (no K8s)
├── .gitignore                      # Ignores node_modules, terraform state, .env
│
├── mern-project/
│   ├── client/                     # React frontend
│   │   ├── src/
│   │   ├── public/
│   │   ├── package.json
│   │   └── Dockerfile              # Multi-stage build
│   │
│   └── server/                     # Express backend
│       ├── server.mjs              # Entry point (ES modules)
│       ├── routes/
│       │   ├── record.mjs          # CRUD endpoints
│       │   └── healthcheck.mjs     # Health check
│       ├── db/
│       │   └── conn.mjs            # MongoDB connection
│       ├── package.json
│       └── Dockerfile              # Node 18 alpine
│
├── python-project/
│   ├── ETL.py                      # GitHub API fetch
│   ├── entrypoint.sh                # Runs ETL.py, POSTs alert-webhook.sh on non-zero exit
│   ├── alert-webhook.sh            # Copy of scripts/alert-webhook.sh (Docker build context)
│   ├── requirements.txt            # requests library
│   └── Dockerfile                  # Python 3.11 alpine
│
├── terraform/
│   ├── local/                      # minikube path (Phase 1)
│   │   ├── main.tf, variables.tf, mongo.tf, app.tf
│   │   └── terraform.tfvars.example / terraform.tfvars (gitignored)
│   ├── modules/mern-app/           # Shared module: Backend/Frontend/Ingress/CronJob/HPA
│   │   ├── backend.tf, frontend.tf, ingress.tf, etl-cronjob.tf, hpa.tf, secrets.tf
│   │   └── variables.tf, outputs.tf
│   ├── infra-gcp/                  # GKE Autopilot, Artifact Registry, WIF, Secret Manager (webhook)
│   │   └── *.tf, terraform.tfvars.example
│   └── k8s-gcp/                    # Calls modules/mern-app with cloud values
│       └── *.tf, terraform.tfvars.example
│
├── .github/workflows/
│   ├── ci.yml                      # Build (=test gate) + push to Artifact Registry, on push to main
│   └── deploy.yml                  # workflow_dispatch: terraform apply k8s-gcp + smoke-test.sh
│
├── scripts/
│   ├── alert-webhook.sh            # POST failure alerts to Discord/Slack
│   └── smoke-test.sh               # Endpoint sanity checks + CronJob test
│
├── screenshots/                     # Deployment evidence (frontend, records, cluster state)
│
├── docs/adr/                        # Architecture decision records
├── CONTEXT.md                       # Resolved domain terms glossary
│
└── _plans/
    ├── FINISHED_01_local-k8s-implementation.md  # Phase 1 strategy & decisions
    └── 02_cloud-cicd-implementation.md          # Phase 2 strategy & decisions
```

## References

- **Kubernetes**: https://kubernetes.io/docs/
- **minikube**: https://minikube.sigs.k8s.io/
- **Terraform Kubernetes Provider**: https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs
- **Express.js**: https://expressjs.com/
- **React**: https://react.dev/
- **MongoDB**: https://docs.mongodb.com/
