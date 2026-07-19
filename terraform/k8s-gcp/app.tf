locals {
  registry = var.artifact_registry_repo_url
}

module "mern_app" {
  source = "../modules/mern-app"

  namespace          = "default"
  backend_image      = "${local.registry}/mern-backend:${var.image_tag}"
  frontend_image     = "${local.registry}/mern-client:${var.image_tag}"
  etl_image          = "${local.registry}/etl-script:${var.image_tag}"
  image_pull_policy  = "IfNotPresent"
  ingress_class_name = "gce"
  mongo_uri          = "mongodb://mongo:27017"
  webhook_url        = data.google_secret_manager_secret_version.webhook_url.secret_data

  hpa_enabled = true

  depends_on = [kubernetes_deployment.mongo]
}
