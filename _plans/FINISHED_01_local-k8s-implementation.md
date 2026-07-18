# Baykar DevOps Case — Local K8s Implementation Plan

## Context

Baykar's "Server Systems and DevOps Engineer" technical case (`coverletter/Baykar - Server Systems and DevOps Engineer/DevOps CASE/` in careersel repo, brief in `Case Tanıtım Metni_Tr.txt`) asks for a production-style deployment of two stub projects: a MERN CRUD app and a 4-line Python ETL script. This is **not being submitted** — the deadline context has passed; this is now a practice/portfolio exercise to actually build the skills the case claims to test, sequenced to avoid burning cloud money or CI complexity before the core deployment is proven to work.

Code lives here at `~/docs/baykar_case_file` as its own git repo, consistent with careersel's `CLAUDE.md` convention that actual code lives under `~/docs/` and not inside the career-docs repo. The stub source (`mern-project/`, `python-project/ETL.py`) was copied in as the starting point.

Decisions locked via grilling session:
- **Cluster:** minikube (not kind), local only for now.
- **IaC:** Terraform using the `kubernetes` provider, targeting minikube directly — not unrunnable AWS-shaped Terraform. Docs will note how it maps to EKS/GKE if ever taken further.
- **CI/CD:** deferred entirely to a later, separate phase. Not part of this plan's scope.
- **Registry:** none — images built straight into minikube's Docker daemon (`eval $(minikube docker-env)`), `imagePullPolicy: Never`.
- **Mongo persistence:** Deployment (replicas: 1) + PersistentVolumeClaim, not a full StatefulSet.
- **Exposure:** nginx Ingress (`minikube addons enable ingress`), single entrypoint, `/api/*` → Express, `/` → React.
- **Secrets:** K8s `Secret` objects populated via Terraform variables from a gitignored `terraform.tfvars`, mirroring the existing `.env-example` convention already in `mern-project/server/`.
- **Logging/alerting:** minimal — stdout structured logs (captured via `kubectl logs`), plus a webhook-on-failure script for the ETL CronJob (Discord/Slack, whichever Batu has configured) and pod-crash alerts via a simple failure hook. No Loki/Grafana/Prometheus — brief's Turkish text only asks for logging + alerts on critical events, no stack mandated.
- **Testing:** add a thin smoke-test layer — script(s) hitting each endpoint and checking exit codes / expected responses, plus a check that a CronJob run actually completes. Not full unit/integration coverage of the (unmodified) stub app logic.

## Scope: Phase 1 only (this plan)

Get everything **fully operational locally** end-to-end. CI/CD and any real-cloud extension is explicitly Phase 2, out of scope here, tackled later once Phase 1 is proven.

## Repo structure (`~/docs/baykar_case_file/`)

```
baykar_case_file/
├── README.md                    # architecture, deploy steps, challenges (final deliverable doc)
├── mern-project/
│   ├── client/                  # copied from stub, + Dockerfile
│   ├── server/                  # copied from stub, + Dockerfile
├── python-project/
│   ├── ETL.py                   # copied from stub
│   └── Dockerfile
├── docker-compose.yml           # local sanity check before K8s
├── terraform/
│   ├── main.tf                  # kubernetes provider config
│   ├── mongo.tf                 # Deployment + PVC + Service
│   ├── backend.tf               # Express Deployment + Service
│   ├── frontend.tf               # React Deployment + Service
│   ├── ingress.tf               # nginx Ingress routing rules
│   ├── etl-cronjob.tf            # CronJob, 1hr schedule
│   ├── secrets.tf                # kubernetes_secret resource, reads from var
│   ├── variables.tf
│   ├── terraform.tfvars.example  # committed template (mirrors .env-example)
│   └── terraform.tfvars          # gitignored, real local values
├── scripts/
│   ├── alert-webhook.sh          # posts to Discord/Slack on failure, called by CronJob on non-zero exit
│   └── smoke-test.sh             # curl-based endpoint checks + CronJob-fired check
└── .gitignore                    # terraform.tfvars, terraform state, node_modules, etc.
```

## Implementation steps

1. **Bootstrap repo** — `git init` at `~/docs/baykar_case_file`, copy `mern-project/` and `python-project/` in from the careersel stub folder, add `.gitignore`.

2. **Dockerize** — write Dockerfiles for `client` (multi-stage: build React, serve via nginx or `serve`), `server` (Node/Express, multi-stage if TS build step exists), `ETL.py` (slim Python base image). Verify with `docker-compose.yml` (Mongo + backend + frontend) — `docker-compose up`, confirm CRUD works against Mongo, all client pages load. This proves the app itself before touching K8s.

3. **Terraform → minikube** — `terraform/` using `kubernetes` provider pointed at minikube's kubeconfig context. Resources: Mongo (Deployment+PVC+Service), backend (Deployment+Service), frontend (Deployment+Service), Ingress tying frontend/backend together, Secret for Mongo URI sourced from `terraform.tfvars`. `terraform apply`, verify via Ingress URL that CRUD still works end-to-end on the cluster.

4. **ETL as CronJob** — `etl-cronjob.tf` defines a K8s CronJob, schedule `0 * * * *` (hourly), using the ETL Docker image. Wrap `ETL.py` invocation in `scripts/alert-webhook.sh` so a non-zero exit triggers a webhook notification — satisfies the "alerts for critical events" requirement without extra infra. Verify by manually triggering a Job from the CronJob template and checking logs.

5. **Logging/alerting** — confirm `kubectl logs` shows structured output for backend, frontend, and ETL pods (add basic structured logging in each if the stub doesn't already log meaningfully). Wire pod-crash alerting via the same webhook script pattern (e.g. a lightweight liveness-probe-failure hook, or a `kubectl` watch script — pick whichever is less infra at implementation time).

6. **Smoke tests** — `scripts/smoke-test.sh`: curl `/api/healthcheck` and CRUD endpoints, check frontend root returns 200 and expected HTML, check a manually-triggered CronJob Job completes with exit 0. Not full unit tests of stub app logic — proves the deployment works, not the (unmodified, given) app code.

7. **Docs** — `README.md` at repo root: architecture diagram (ASCII or simple image), step-by-step deploy instructions (minikube start → docker-env → build images → terraform apply → ingress addon → smoke test), challenges encountered, and a short section mapping the local Terraform setup to what would change for a real AWS/GCP deploy (EKS instead of minikube, ECR instead of local daemon, etc.) — answers the brief's "cloud platform of choice" language honestly without pretending cloud resources were actually provisioned.

## Verification

- `docker-compose up` → CRUD works, all client pages load, Mongo connected (satisfies README.md acceptance criteria #1–3 for mern-project).
- `minikube start` → `terraform apply` → Ingress URL reachable, same CRUD flow works on-cluster.
- Manually trigger one Job from the ETL CronJob, confirm exit 0 and expected log output; confirm schedule is `0 * * * *` in the CronJob spec (satisfies python-project acceptance criteria: "ETL.py file should run every 1 hour").
- Force one failure (e.g. temporarily break Mongo URI) and confirm the webhook alert fires — proves the alerting path isn't just theoretical.
- Run `scripts/smoke-test.sh` clean, all checks pass.
- Screenshots taken at each verified stage for the README, matching the brief's "screenshots proving deployment works" ask (kept for your own record, not for submission).
