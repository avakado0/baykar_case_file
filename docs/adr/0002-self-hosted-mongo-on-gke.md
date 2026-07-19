---
status: accepted
---

# Self-hosted MongoDB on GKE, not Atlas

ADR-0001 chose MongoDB Atlas (M0 free tier) for the cloud path, reasoning that the app's `ATLAS_URI` env var name signaled the originally-intended architecture and that it removed a stateful workload from Autopilot. In practice, the only available Atlas organization had a stuck billing-delinquency flag that disabled its Public API (`PUBLIC_API_DISABLED_DELINQUENT_ORG`, HTTP 402) even with a $0 pending invoice — not resolvable from the UI in the time available under an 18-hour submission deadline, and creating a fresh Atlas account/org mid-deploy added more external-dependency risk than it removed.

We reverted to self-hosting MongoDB inside the GKE cluster (`terraform/k8s-gcp/mongo.tf`): same Deployment + PersistentVolumeClaim + Service shape as `terraform/local/mongo.tf`, using GKE's `standard-rwo` storage class instead of minikube's `standard`. This removes the `mongodbatlas` Terraform provider, the Atlas-related Secret Manager secret, and every Atlas-specific variable — one less external account and API dependency in the deploy path.

## Consequences

- The cluster is no longer fully stateless; one Mongo pod carries a PVC. Acceptable trade-off given GKE Autopilot still bills the same either way per-pod, and deletion between sessions still stops billing (PVC/PersistentDisk cost is minor and also destroyed on `terraform destroy`).
- `mongo_uri` for the cloud path is now a plain `mongodb://mongo:27017` string (not a secret — it's just an in-cluster DNS name), so it's passed directly to the module rather than fetched from Secret Manager. Secret Manager now only holds the webhook URL.
- If Atlas is revisited later (e.g. a clean org becomes available), reintroducing it means restoring `atlas.tf`, the `mongodbatlas` provider block, and the Atlas Secret Manager wiring removed here — see the git history around this ADR for the removed shape.
