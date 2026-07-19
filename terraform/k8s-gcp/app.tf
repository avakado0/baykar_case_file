locals {
  registry = var.artifact_registry_repo_url
}

module "mern_app" {
  source = "../modules/mern-app"

  namespace         = "default"
  backend_image     = "${local.registry}/mern-backend:${var.image_tag}"
  frontend_image    = "${local.registry}/mern-client:${var.image_tag}"
  etl_image         = "${local.registry}/etl-script:${var.image_tag}"
  image_pull_policy = "IfNotPresent"
  mongo_uri         = "mongodb://mongo:27017"
  webhook_url       = data.google_secret_manager_secret_version.webhook_url.secret_data

  # GKE's legacy Ingress-GCE controller never provisions a load balancer on
  # this cluster (no IngressClass "gce" registered, zero backend-services
  # created after 10+ min) — see docs/adr/0003-loadbalancer-services-not-ingress.md.
  # Direct LoadBalancer Services are core cloud-controller-manager behavior,
  # not dependent on that addon.
  create_ingress        = false
  frontend_service_type = "LoadBalancer"
  backend_service_type  = "LoadBalancer"

  hpa_enabled = true

  depends_on = [kubernetes_deployment.mongo]
}
