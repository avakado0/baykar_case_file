---
status: accepted
---

# Direct LoadBalancer Services on GKE, not GCE Ingress

ADR-0001 chose a GCE HTTP(S) Load Balancer via native GKE Ingress (`ingressClassName: gce`) for cloud access — bare external IP, HTTP only, least setup. In practice, on this cluster's GKE version, the legacy Ingress-GCE controller never provisioned anything: no `IngressClass` named `gce` was ever registered, the `Ingress` object accumulated zero events after 10+ minutes, and `gcloud compute backend-services list` / `url-maps list` stayed empty throughout. Root cause not confirmed (likely this GKE version has moved the default L7 path toward Gateway API), but diagnosing further wasn't worth the time against a submission deadline.

Switched `terraform/k8s-gcp` to expose `frontend` and `backend` directly as `type: LoadBalancer` Services (`terraform/modules/mern-app` gained `create_ingress`, `frontend_service_type`, `backend_service_type` variables to support this without touching the local/minikube path, which keeps its working nginx Ingress unchanged). `LoadBalancer` Services are handled by the GCP cloud-controller-manager directly — core, well-tested Kubernetes cloud-provider integration, not dependent on whatever changed in the Ingress-GCE addon.

## Consequences

- Two external IPs instead of one: frontend on `:3000`, backend on `:5050`. No more single-host path routing (`/api`, `/record`, `/healthcheck` on the same IP as `/`).
- `scripts/smoke-test.sh` now accepts `<frontend-ip> <backend-ip>` for the cloud case (falls back to single-IP nginx-Ingress mode when called with zero or one argument, so the local/minikube path is unaffected).
- Both LoadBalancer Services provision their own GCP Forwarding Rule + external IP — a small additional cost over a single shared Ingress IP. Acceptable for a short-lived, torn-down-between-sessions deployment.
- If Gateway API turns out to be the actual reason classic Ingress didn't work, migrating to a `Gateway`+`HTTPRoute` would restore single-IP path routing — not attempted here due to time constraints.
