---
status: accepted
---

# Frontend API URL baked in at build time, not runtime-configured

The stub client hardcoded `fetch("http://localhost:5050/...")` everywhere — harmless on minikube where both services shared a private cluster IP space, but broken once the frontend runs at a real public IP (`terraform/k8s-gcp` exposes frontend and backend as two separate `LoadBalancer` Services, see ADR-0003): Chrome's Private Network Access policy blocks a page served from a public address from fetching a `localhost`/loopback address, so a real browser hitting the live site gets `Failed to fetch` on every API call, even though server-to-server curl checks (smoke tests) pass fine.

Fixed by reading `process.env.REACT_APP_API_URL` (falling back to `http://localhost:5050` — local/minikube/docker-compose behavior unchanged) in all four client files, and baking it in at Docker build time via a `REACT_APP_API_URL` build arg (Create React App inlines `process.env.REACT_APP_*` at build time, there's no runtime env injection for a static SPA served by `serve`). `ci.yml` passes `--build-arg REACT_APP_API_URL=${{ vars.BACKEND_URL }}` only for the `mern-client` build; `BACKEND_URL` is a plain (non-secret) GitHub Actions repo variable holding the backend LoadBalancer's external IP.

## Consequences

- `BACKEND_URL` must be updated (and the frontend image rebuilt via `ci.yml`) if the backend Service is ever deleted and recreated with a new external IP — GCP normally preserves the same IP across Service updates/pod rollouts, only reassigning on Service deletion.
- This is a build-time bake, not a runtime config: changing `BACKEND_URL` alone does nothing until `ci.yml` runs again and produces a new image.
- If the split-LoadBalancer approach (ADR-0003) is later replaced with a working single-IP Ingress or Gateway, this whole build-arg mechanism becomes unnecessary — the frontend could revert to a relative `fetch("/api/...")` path instead.
