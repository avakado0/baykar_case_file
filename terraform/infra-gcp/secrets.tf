resource "google_secret_manager_secret" "webhook_url" {
  secret_id = "mern-webhook-url"

  replication {
    auto {}
  }

  depends_on = [google_project_service.required]
}

resource "google_secret_manager_secret_version" "webhook_url" {
  secret      = google_secret_manager_secret.webhook_url.id
  secret_data = var.webhook_url
}
