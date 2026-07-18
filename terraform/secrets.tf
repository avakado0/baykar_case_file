resource "kubernetes_secret" "mongo_credentials" {
  metadata {
    name      = "mongo-credentials"
    namespace = var.namespace
  }

  type = "Opaque"

  data = {
    ATLAS_URI = base64encode(var.mongo_uri)
  }
}
