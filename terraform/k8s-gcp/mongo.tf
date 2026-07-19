resource "kubernetes_persistent_volume_claim" "mongo_pvc" {
  # standard-rwo uses VolumeBindingMode WaitForFirstConsumer — the PVC only
  # binds once a Pod mounting it is scheduled, so don't block apply on Bound.
  wait_until_bound = false

  metadata {
    name      = "mongo-pvc"
    namespace = "default"
  }

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "standard-rwo" # GKE Autopilot's default Persistent Disk storage class

    resources {
      requests = {
        storage = "1Gi"
      }
    }
  }
}

resource "kubernetes_deployment" "mongo" {
  metadata {
    name      = "mongo"
    namespace = "default"
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "mongo"
      }
    }

    template {
      metadata {
        labels = {
          app = "mongo"
        }
      }

      spec {
        container {
          image = "mongo:latest"
          name  = "mongo"

          port {
            container_port = 27017
          }

          args = ["mongod", "--noauth"]

          volume_mount {
            name       = "mongo-storage"
            mount_path = "/data/db"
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

        volume {
          name = "mongo-storage"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.mongo_pvc.metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "mongo" {
  metadata {
    name      = "mongo"
    namespace = "default"
  }

  spec {
    selector = {
      app = "mongo"
    }

    port {
      port        = 27017
      target_port = 27017
    }

    type = "ClusterIP"
  }
}
