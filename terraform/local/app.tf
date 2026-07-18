module "mern_app" {
  source = "../modules/mern-app"

  namespace          = var.namespace
  backend_image      = var.backend_image
  frontend_image     = var.frontend_image
  etl_image          = var.etl_image
  image_pull_policy  = "Never"
  ingress_class_name = "nginx"
  mongo_uri          = var.mongo_uri
  webhook_url        = var.webhook_url

  hpa_enabled = true

  depends_on = [kubernetes_deployment.mongo]
}
