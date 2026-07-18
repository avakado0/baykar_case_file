resource "kubernetes_deployment" "backend" {
  metadata {
    name      = "backend"
    namespace = var.namespace
  }

  spec {
    replicas = 2

    selector {
      match_labels = {
        app = "backend"
      }
    }

    template {
      metadata {
        labels = {
          app = "backend"
        }
      }

      spec {
        container {
          image              = var.backend_image
          name               = "backend"
          image_pull_policy  = "Never"

          port {
            container_port = 5050
          }

          env {
            name  = "ATLAS_URI"
            value = var.mongo_uri
          }

          startup_probe {
            http_get {
              path   = "/healthcheck"
              port   = 5050
            }
            failure_threshold = 30
            period_seconds    = 10
          }

          liveness_probe {
            http_get {
              path   = "/healthcheck"
              port   = 5050
            }
            initial_delay_seconds = 30
            period_seconds        = 10
          }

          readiness_probe {
            http_get {
              path   = "/healthcheck"
              port   = 5050
            }
            initial_delay_seconds = 10
            period_seconds        = 5
          }

          resources {
            requests = {
              memory = "128Mi"
              cpu    = "100m"
            }
            limits = {
              memory = "512Mi"
              cpu    = "500m"
            }
          }
        }

        depends_on {
          deployment = kubernetes_deployment.mongo.metadata[0].name
        }
      }
    }
  }

  depends_on = [kubernetes_deployment.mongo]
}

resource "kubernetes_service" "backend" {
  metadata {
    name      = "backend"
    namespace = var.namespace
  }

  spec {
    selector = {
      app = kubernetes_deployment.backend.metadata[0].labels.app
    }

    port {
      port        = 5050
      target_port = 5050
    }

    type = "ClusterIP"
  }
}
