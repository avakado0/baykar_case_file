---
status: superseded by ADR-0002 (Atlas decision only; GKE Autopilot / WIF / manual deploy gate decisions below still stand)
---

# Phase 2 cloud architecture: GKE Autopilot, Atlas, keyless CI auth, no shared Terraform state

Phase 2 needed to add real cloud deployment and CI/CD on top of Phase 1's local minikube setup, for a time-boxed submission with a strong preference for not leaving cloud resources billing between sessions. We chose **GKE Autopilot** (bills per-pod, no node-pool management — scaling workloads to zero between sessions stops billing entirely, unlike GKE Standard's always-on node pools) over GKE Standard or EKS/AWS. We chose **MongoDB Atlas (M0 free tier)** over continuing to self-host Mongo on the cluster — the app's own `ATLAS_URI` env var name already signaled this was the originally intended architecture, and it removes a stateful workload from an otherwise stateless Autopilot cluster. CI authenticates to GCP via **Workload Identity Federation**, not a long-lived service-account key in GitHub Secrets — keyless, directly addresses the brief's security-considerations line, and nothing to rotate or leak.

## Considered options

- **Sharing Terraform state between `infra-gcp` and `k8s-gcp` via `terraform_remote_state`**: rejected after discovering it doesn't work from a GitHub Actions runner when the state is local-only (the default, no GCS backend configured) — the runner has no access to a file that only exists on the developer's machine. Instead, `k8s-gcp` takes the handful of values it needs (GKE cluster name/location, Artifact Registry URL, Secret Manager secret IDs) as plain Terraform variables, copied manually from `terraform output` into tfvars and GitHub Actions repo variables. A GCS remote backend would remove this manual copy step but adds a bucket-provisioning prerequisite; not worth it at this scale.
- **Auto-deploying `k8s-gcp` on every push to `main`**: rejected in favor of gating the actual deploy behind `workflow_dispatch`. The brief requires the pipeline to *automate* build/test/deploy, which a one-click manual trigger still satisfies — it doesn't require every push to trigger a live cloud deploy. Continuous cloud billing on every commit wasn't an acceptable trade-off for a project torn down between sessions.

## Consequences

- Whoever runs `terraform apply` on `k8s-gcp` locally or via CI must have current values for `gke_cluster_name`, `gke_location`, and `artifact_registry_repo_url` — these will silently go stale if `infra-gcp` is ever re-applied with different names and the copy isn't repeated.
- Atlas network access is `0.0.0.0/0` (see `terraform/infra-gcp/atlas.tf`) because GKE Autopilot pod egress IPs aren't static/predictable. Tightening this (e.g. via Cloud NAT with a reserved static IP) is a documented follow-up, not implemented here.
