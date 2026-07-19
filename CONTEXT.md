# Baykar Case File

Portfolio exercise deploying a MERN CRUD app and a Python ETL script to Kubernetes, first locally (minikube) then to GCP, with CI/CD. This glossary resolves terms used across both phases' plans and Terraform layout.

## Language

**Phase**:
A scoped slice of the case brief's requirements, executed and verified independently. Phase 1 = local minikube deployment. Phase 2 = cloud (GCP) + CI/CD.
_Avoid_: Milestone, sprint

**local path** / `terraform/local/`:
The minikube-targeted Terraform root config: self-hosted Mongo, `imagePullPolicy: Never`, nginx Ingress. Unchanged by Phase 2.
_Avoid_: "the original terraform folder"

**cloud path**:
The GCP-targeted Terraform roots (`infra-gcp` + `k8s-gcp`) plus the GitHub Actions workflows that drive them. Mongo is self-hosted on GKE (see [[0002-self-hosted-mongo-on-gke]]) — Atlas was tried first and abandoned after a stuck billing block.
_Avoid_: "the GKE stuff"

**`modules/mern-app`**:
The shared Terraform module defining Backend/Frontend Deployment+Service, Ingress, ETL CronJob, and HPA. Both the local path and the cloud path call it with different inputs (image refs, pull policy, ingress class, secret values) so the two paths can't silently drift apart.
_Avoid_: "the terraform module" (there's only one, but be precise anyway)

**`infra-gcp`**:
Terraform root that provisions cloud infrastructure that rarely changes: GKE Autopilot cluster, Artifact Registry, Workload Identity Federation, GCP Secret Manager secret (webhook URL). Applied manually, infrequently.
_Avoid_: "the GCP terraform"

**`k8s-gcp`**:
Terraform root that provisions the actual app workloads on GKE by calling `modules/mern-app`. Applied by `deploy.yml` on every manual trigger. Depends on `infra-gcp` having already been applied once (reads its outputs as plain variables, not via `terraform_remote_state` — see [[0001-phase2-cloud-architecture]]).
_Avoid_: confusing this with `infra-gcp` — one is infrequent/manual, the other is the recurring deploy target

**deploy trigger**:
The event that causes `deploy.yml` (the actual `terraform apply` of `k8s-gcp`) to run. Resolved as **manual** (`workflow_dispatch`) — distinct from the **build trigger** for `ci.yml`, which is automatic on every push to `main`.
_Avoid_: using "CI/CD trigger" for both — they're different events on purpose

## Relationships

- A **Phase** has a **plan** in `_plans/`, locked via a grilling session, and a **Verification Checklist** in `CLAUDE.md`/`README.md`
- The **cloud path** and the **local path** both depend on `modules/mern-app`, but never on each other
- `k8s-gcp` depends on `infra-gcp`'s outputs (Artifact Registry URL, Secret Manager secret IDs, GKE cluster name/location), copied manually into tfvars/GitHub Actions vars, not read via shared Terraform state

## Example dialogue

> **Dev:** "Should `deploy.yml` run on every push, like `ci.yml` does?"
> **Domain expert:** "No — the **build trigger** is automatic, the **deploy trigger** is manual. GKE bills continuously; we don't want a cloud deploy on every commit."

## Flagged ambiguities

- "the plan" was ambiguous between plan-mode's scratch file and the checked-in `_plans/` copy — resolved: `_plans/` is canonical (see `CLAUDE.md` → Planning & Documentation).
