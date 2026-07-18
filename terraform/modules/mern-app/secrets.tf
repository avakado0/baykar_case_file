resource "kubernetes_secret" "app" {
  metadata {
    name      = "mern-app-secrets"
    namespace = var.namespace
  }

  type = "Opaque"

  data = {
    ATLAS_URI   = base64encode(var.mongo_uri)
    WEBHOOK_URL = base64encode(var.webhook_url)
  }
}
