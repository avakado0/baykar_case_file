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
cd terraform

# Build images directly into minikube's Docker daemon
docker build -t mern-backend ../mern-project/server -f ../mern-project/server/Dockerfile
docker build -t mern-client ../mern-project/client -f ../mern-project/client/Dockerfile
docker build -t etl-script ../python-project -f ../python-project/Dockerfile

# Verify images
docker images | grep -E "mern|etl"
```

### 3. Deploy with Terraform

```bash
cd terraform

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

## Mapping to Cloud Platforms

### AWS EKS
```hcl
# Replace minikube provider with EKS
provider "kubernetes" {
  host                   = aws_eks_cluster.main.endpoint
  cluster_ca_certificate = base64decode(aws_eks_cluster.main.certificate_authority[0].data)
  token                  = data.aws_eks_auth.main.token
}

# Replace local images with ECR registry
backend_image = "123456789.dkr.ecr.us-east-1.amazonaws.com/mern-backend:latest"
frontend_image = "123456789.dkr.ecr.us-east-1.amazonaws.com/mern-client:latest"
etl_image = "123456789.dkr.ecr.us-east-1.amazonaws.com/etl-script:latest"

# Set imagePullPolicy: IfNotPresent
# Add ECR credentials as imagePullSecret
```

### GCP GKE
```hcl
# Similar to EKS, replace with GKE credentials
provider "kubernetes" {
  host  = google_container_cluster.main.endpoint
  token = data.google_client_config.default.access_token
}

# Replace images with Google Artifact Registry
backend_image = "us-central1-docker.pkg.dev/PROJECT/REPO/mern-backend:latest"
```

### Key Changes for Production Cloud:
1. **Registry**: Push to ECR/Artifact Registry instead of local daemon
2. **Credentials**: Use cloud provider auth instead of kubeconfig
3. **Cluster**: Use managed control plane (EKS/GKE) instead of minikube
4. **Storage**: Use cloud-native storage classes (EBS, Persistent Disks)
5. **Networking**: Use cloud load balancers, DNS (Route53, Cloud DNS)
6. **Monitoring**: Integrate CloudWatch, Stack Driver, or Prometheus/Grafana
7. **Secrets**: Use AWS Secrets Manager, GCP Secret Manager (not plain Terraform)

## Verification Checklist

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

## Cleanup

```bash
# Destroy Terraform resources
terraform destroy

# Stop minikube
minikube stop

# Delete minikube cluster
minikube delete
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
│   ├── main.tf                     # Kubernetes provider config
│   ├── variables.tf                # Variable definitions
│   ├── mongo.tf                    # MongoDB Deployment + PVC
│   ├── backend.tf                  # Express Deployment (2x replica)
│   ├── frontend.tf                 # React Deployment (2x replica)
│   ├── ingress.tf                  # nginx Ingress routing
│   ├── etl-cronjob.tf             # ETL CronJob (hourly) + WEBHOOK_URL env
│   ├── secrets.tf                  # Kubernetes Secret
│   ├── terraform.tfvars.example    # Template
│   └── terraform.tfvars            # Local values (gitignored)
│
├── scripts/
│   ├── alert-webhook.sh            # POST failure alerts to Discord/Slack
│   └── smoke-test.sh               # Endpoint sanity checks + CronJob test
│
├── screenshots/                     # Deployment evidence (frontend, records, cluster state)
│
└── _plans/
    └── 01_local-k8s-implementation.md # Implementation strategy & decisions
```

## References

- **Kubernetes**: https://kubernetes.io/docs/
- **minikube**: https://minikube.sigs.k8s.io/
- **Terraform Kubernetes Provider**: https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs
- **Express.js**: https://expressjs.com/
- **React**: https://react.dev/
- **MongoDB**: https://docs.mongodb.com/
