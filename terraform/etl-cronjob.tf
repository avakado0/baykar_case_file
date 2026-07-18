resource "kubernetes_service_account" "etl" {
  metadata {
    name      = "etl-sa"
    namespace = var.namespace
  }
}

resource "kubernetes_cron_job_v1" "etl" {
  metadata {
    name      = "etl-cronjob"
    namespace = var.namespace
  }

  spec {
    schedule = "0 * * * *"

    job_template {
      metadata {}

      spec {
        backoff_limit = 3

        template {
          metadata {}

          spec {
            service_account_name = kubernetes_service_account.etl.metadata[0].name

            container {
              image              = var.etl_image
              name               = "etl"
              image_pull_policy  = "Never"

              env {
                name  = "WEBHOOK_URL"
                value = var.webhook_url
              }

              resources {
                requests = {
                  memory = "64Mi"
                  cpu    = "100m"
                }
                limits = {
                  memory = "256Mi"
                  cpu    = "500m"
                }
              }
            }

            restart_policy = "OnFailure"
          }
        }
      }
    }

    successful_jobs_history_limit = 3
    failed_jobs_history_limit     = 3
  }
}
