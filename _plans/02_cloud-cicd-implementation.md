# Phase 2: Cloud Deployment + CI/CD — Baykar Case, Remaining Brief Requirements

## Context

Phase 1 (local minikube deployment) is complete and verified: Dockerized MERN app + Python ETL, Terraform-provisioned K8s resources on minikube, nginx Ingress, hourly ETL CronJob with webhook alerting (verified end-to-end including a real forced-failure test), smoke tests passing, screenshots captured. This satisfied the *local* acceptance criteria from `_brief/original_stub_README.md`.

The actual case brief (`_brief/Case Tanıtım Metni_Tr.txt`) asks for more than Phase 1 delivered. Two requirements were explicitly deferred in `_plans/01_local-k8s-implementation.md`:

1. **Cloud deployment** — brief: *"seçtiğiniz bir bulut ortamına (örneğin AWS, HWC, GCP) dağıtmaktır"* (deploy to a cloud environment of your choice). Currently minikube-only.
2. **CI/CD pipeline** — brief: *"İşlem hattı, uygulamanın oluşturulmasını, test edilmesini ve dağıtımını otomatikleştirmelidir"* (the pipeline should automate build, test, and deployment). Currently nonexistent.

This is a live, time-boxed submission (18 hours remaining as of the grilling session) — cost-conscious choices below (Autopilot, manual deploy gate) still hold, but scope should stay lean enough to finish and verify within the window. Grilling session below resolved the architecture; this plan captures those decisions before execution.

> **Amendment (during execution)**: the MongoDB Atlas decision below was reversed mid-implementation — the only available Atlas org had a stuck billing-delinquency flag blocking its API, not fixable within the time window. Reverted to self-hosted MongoDB on GKE instead. Full rationale: `docs/adr/0002-self-hosted-mongo-on-gke.md`.
>
> **Amendment 2 (during execution)**: the GCE Ingress access/TLS decision below was also reversed — the Ingress-GCE controller never provisioned anything on this GKE version (no IngressClass registered, zero backend-services created after 10+ min). Reverted to direct `LoadBalancer` Services for frontend and backend. Full rationale: `docs/adr/0003-loadbalancer-services-not-ingress.md`.
>
> Every other decision in this table stands unchanged.

## Decisions Locked (this grilling session)

| Decision | Choice | Why |
|---|---|---|
| Cloud platform | **GCP** | User's choice among AWS/GCP/HWC options |
| GKE mode | **Autopilot** | No node pool management; bills per-pod, so deleting workloads between sessions stops billing entirely — matches the project's stated goal of not burning cloud money |
| CI/CD tool | **GitHub Actions** | Repo has no remote yet but brief requires GitHub submission format; zero extra infra to host |
| GCP auth for CI | **Workload Identity Federation** | Keyless — no long-lived service account key sitting in GitHub Secrets; directly satisfies the brief's security-considerations line |
| CI "test" stage | **Build-as-test + post-deploy smoke test** | Consistent with Phase 1's locked decision that the given stub app's logic is unmodified/untested; `docker build` failure = test failure pre-deploy, `scripts/smoke-test.sh` against the live Ingress IP gates/validates post-deploy |
| Terraform layout | **Split `terraform/infra-gcp` (cloud resources) + `terraform/k8s-gcp` (K8s workloads)**, existing `terraform/` (minikube) untouched and renamed to `terraform/local` | Avoids the chicken-egg problem where the `kubernetes` provider needs a cluster that doesn't exist yet on a from-scratch apply; keeps the local dev loop alive as an independent, still-runnable path |
| K8s resource reuse | **Shared Terraform module** `terraform/modules/mern-app` | Backend/Frontend/Ingress/CronJob/ServiceAccount definitions written once, parameterized by image refs, `image_pull_policy`, ingress class, secret refs — `terraform/local` and `terraform/k8s-gcp` both call it. Prevents local/cloud definitions silently drifting apart |
| MongoDB | **MongoDB Atlas free tier (M0)**, provisioned via Terraform's `mongodbatlas` provider | Cross-referenced code: `db/conn.mjs` reads `process.env.ATLAS_URI` — the variable name itself signals the stub's original intended architecture was Atlas, not self-hosted Mongo. Also removes a stateful workload from an otherwise stateless Autopilot cluster |
| Access / TLS | **GCP HTTP(S) Load Balancer via native GKE Ingress (`gce` class), bare external IP, HTTP only** | Satisfies "web accessible, screenshot-able" with least setup; no domain purchase, no cert-manager, no DNS propagation wait, appropriate for a deployment torn down between demo sessions |
| Deploy trigger | **Build+push automatic on push to main; actual `terraform apply` of `k8s-gcp` gated behind `workflow_dispatch`** | Brief's wording ("automate deployment") is satisfied by a one-click pipeline run — it doesn't mandate the trigger be "every push." Manual gate keeps cloud spend bounded to sessions the user chooses |
| Secrets | **GCP Secret Manager** for Atlas URI + Discord/Slack webhook URL | The README's own "mapping to cloud platforms" section already flagged this as the production-grade change from Phase 1's Terraform-variable approach; now that cloud is real, implement it for real |
| GCP/Atlas account readiness | **Both already exist** | No account/billing/org setup steps needed in the plan — jump straight to provider configuration using existing project ID / org ID (user-supplied, goes in gitignored `terraform.tfvars`) |
| Horizontal scaling | **HPA on backend + frontend**, min 1 / max 3 / target 70% CPU | Brief line 19 explicitly requires the orchestration tool to manage "ölçeklenmesini" (scaling), not just deployment — fixed replica counts don't demonstrate this. Autopilot supports standard `resource` metrics natively, no extra install. Low max caps cost since Autopilot bills per-pod |
| Monitoring | **Screenshot GKE's built-in Cloud Monitoring dashboard**, no extra IaC | Brief line 19 also requires "izlenmesini" (monitoring) — separate from logging (line 23), already satisfied by the webhook alert. GKE Autopilot enables Cloud Monitoring/Logging by default; a dashboard screenshot for the README closes this gap for free instead of standing up Prometheus/Grafana (which CLAUDE.md already deferred as out of scope) |
| Deploy-trigger rationale | **Documented in README only** (Challenges & Solutions or CI/CD section), no ADR | Brief deliverable #5 (line 47) asks docs to explain process/architecture/challenges — that's README's job, not an architecture-decision record. Also fails the ADR bar: flipping `workflow_dispatch` to push-triggered is a one-line reversible YAML change, not hard to reverse |

## Scope of Work

### 1. Terraform restructure
- Rename `terraform/` → `terraform/local/` (minikube path, unchanged behavior)
- New `terraform/modules/mern-app/`: extract Backend Deployment+Service, Frontend Deployment+Service, Ingress, ETL CronJob+ServiceAccount as a parameterized module (inputs: image refs, `image_pull_policy`, `ingress_class_name`, mongo URI ref, webhook URL ref, namespace, replica counts). Add `kubernetes_horizontal_pod_autoscaler_v2` for backend + frontend (min 1, max 3, target 70% CPU). Both `local` and `k8s-gcp` root configs call this module (HPA can be a module input toggle if `local`/minikube shouldn't carry it — decide at execution time, but default on).
- New `terraform/infra-gcp/`: `google` provider (project already exists — just needs project ID var), provisions:
  - GKE Autopilot cluster
  - Artifact Registry repo (replaces local Docker daemon / `mern-backend`, `mern-client`, `etl-script` become `REGION-docker.pkg.dev/PROJECT/REPO/...`)
  - Workload Identity Federation pool + provider + IAM bindings for GitHub Actions
  - GCP Secret Manager secrets (Atlas URI, webhook URL) — values supplied via `terraform.tfvars`, never written to state in a K8s Secret
  - `mongodbatlas` provider resources: project, M0 cluster, database user, network access entry (org ID + API keys as Terraform variables, same gitignored-tfvars pattern as Phase 1)
  - Outputs: GKE cluster endpoint/CA cert, Artifact Registry URL, Atlas connection string (sensitive output), Secret Manager secret IDs
- New `terraform/k8s-gcp/`: `kubernetes` provider configured from `infra-gcp` outputs (via `terraform_remote_state` data source or manual output copy — decide at execution time based on whether state is local or remote), calls `modules/mern-app` with cloud values (Artifact Registry images, `image_pull_policy = IfNotPresent`, `ingress_class_name = "gce"`, Secret Manager refs instead of plaintext vars)

### 2. GitHub Actions
- `.github/workflows/ci.yml`: on push/PR to main — `docker build` for backend, frontend, ETL (build failure = test failure, per locked decision); on success, authenticate via Workload Identity Federation and push all three images to Artifact Registry
- `.github/workflows/deploy.yml`: `workflow_dispatch` only — authenticates via WIF, runs `terraform apply` for `terraform/k8s-gcp` (assumes `infra-gcp` was already applied once, manually, since cluster/registry/Atlas creation is infrequent), then runs `scripts/smoke-test.sh` against the GKE Ingress external IP as a post-deploy gate

### 3. Repo needs a GitHub remote
No remote configured yet (checked: `git remote -v` empty). Needs `gh repo create` or manual push before Actions can run — flag this as an early execution step, confirm with user before creating anything (repo creation is a "creating public content" action requiring explicit permission per operating guidelines).

### 4. Documentation updates
- `CONTEXT.md` (new): capture resolved terms — "Phase 2" scope boundary, `mern-app` module meaning, `infra-gcp`/`k8s-gcp` layer split, "deploy workflow" = manual `workflow_dispatch`
- `docs/adr/0001-phase2-cloud-architecture.md` (new): document the bundled cloud-architecture decisions above (GKE Autopilot vs Standard, WIF vs SA key, Atlas vs self-hosted, Terraform layer split) — these are hard-to-reverse, non-obvious without context, and each was a real trade-off, meeting the ADR bar
- `README.md`: replace the speculative "Mapping to Cloud Platforms" section (currently hypothetical EKS/GKE snippets) with the actual GCP deployment steps, architecture diagram update (Atlas instead of self-hosted Mongo, GCP LB instead of nginx-ingress), and new screenshots against the live external IP; add a Cloud Monitoring dashboard screenshot (satisfies brief's "izlenmesini" line); add a short callout in Challenges & Solutions or the CI/CD section explaining why `deploy.yml` is `workflow_dispatch`-gated instead of push-triggered (cost control, pipeline still automates the deploy step once invoked)
- `_plans/02_cloud-cicd-implementation.md` (this file): formal Phase 2 plan doc, per the project's existing convention of numbered plan files

### 5. Re-verification on cloud
Repeat the same verification battery already run locally, against the real GKE deployment:
- CRUD via the GCP Load Balancer external IP
- ETL CronJob manual trigger, confirm exit 0
- Forced ETL failure, confirm Secret-Manager-sourced webhook URL still fires the alert correctly
- `scripts/smoke-test.sh` against the external IP (script already accepts an IP override arg)
- New screenshots for README (live app + Cloud Monitoring dashboard)
- HPA present and reporting on both backend/frontend (`kubectl get hpa`)
- `terraform destroy` (or scale Autopilot workloads to zero) documented as the cost-control teardown step

## Critical Files

- `terraform/local/*.tf` — renamed from current `terraform/`, otherwise unchanged
- `terraform/modules/mern-app/*.tf` — new, extracted from current `backend.tf`, `frontend.tf`, `ingress.tf`, `etl-cronjob.tf`
- `terraform/infra-gcp/*.tf` — new
- `terraform/k8s-gcp/*.tf` — new
- `.github/workflows/ci.yml`, `.github/workflows/deploy.yml` — new
- `mern-project/server/db/conn.mjs` — no code change needed; confirms `ATLAS_URI` usage already matches the Atlas plan
- `README.md`, `CLAUDE.md` (repo structure section needs the new terraform/ layout), `_plans/02_cloud-cicd-implementation.md`, `CONTEXT.md`, `docs/adr/0001-phase2-cloud-architecture.md`

## Verification

1. `terraform -chdir=terraform/infra-gcp apply` succeeds; GKE cluster, Artifact Registry, Atlas cluster, Secret Manager entries, WIF pool all show up in GCP/Atlas consoles
2. Push a commit to main → `ci.yml` builds all 3 images and pushes to Artifact Registry (check via `gcloud artifacts docker images list`)
3. Manually trigger `deploy.yml` → `terraform/k8s-gcp` applies cleanly, GKE Ingress gets an external IP
4. `curl http://<external-ip>/healthcheck` and full CRUD cycle succeed, matching the local verification already done
5. `kubectl create job --from=cronjob/etl-cronjob` on GKE completes exit 0; forced-failure variant confirms webhook fires via Secret-Manager-sourced URL
6. `scripts/smoke-test.sh <external-ip>` passes all 7 checks
7. Screenshots captured against the real external IP, replacing/supplementing the local ones in README — plus one of the GKE Cloud Monitoring dashboard
8. `kubectl get hpa` shows backend + frontend HPAs active with min 1 / max 3 / target 70% CPU
9. `terraform destroy` on both `k8s-gcp` and `infra-gcp` (Atlas cluster + GKE cluster torn down) confirms clean teardown with no orphaned billing resources
