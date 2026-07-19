resource "kubernetes_secret" "app" {
  metadata {
    name      = "mern-app-secrets"
    namespace = var.namespace
  }

  type = "Opaque"

  # The kubernetes_secret resource base64-encodes `data` values itself before
  # sending them to the API — wrapping in base64encode() here double-encodes.
  data = {
    ATLAS_URI   = var.mongo_uri
    WEBHOOK_URL = var.webhook_url
  }
}
