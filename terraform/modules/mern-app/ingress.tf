resource "kubernetes_ingress_v1" "main" {
  count = var.create_ingress ? 1 : 0

  metadata {
    name      = "main"
    namespace = var.namespace
  }

  spec {
    ingress_class_name = var.ingress_class_name

    rule {
      http {
        path {
          path      = "/"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service.frontend.metadata[0].name
              port {
                number = 3000
              }
            }
          }
        }

        path {
          path      = "/api"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service.backend.metadata[0].name
              port {
                number = 5050
              }
            }
          }
        }

        path {
          path      = "/record"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service.backend.metadata[0].name
              port {
                number = 5050
              }
            }
          }
        }

        path {
          path      = "/healthcheck"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service.backend.metadata[0].name
              port {
                number = 5050
              }
            }
          }
        }
      }
    }
  }

  depends_on = [
    kubernetes_service.frontend,
    kubernetes_service.backend
  ]
}
