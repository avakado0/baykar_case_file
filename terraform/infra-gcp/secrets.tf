resource "google_secret_manager_secret" "atlas_uri" {
  secret_id = "mern-atlas-uri"

  replication {
    auto {}
  }

  depends_on = [google_project_service.required]
}

resource "google_secret_manager_secret_version" "atlas_uri" {
  secret      = google_secret_manager_secret.atlas_uri.id
  secret_data = "mongodb+srv://${var.atlas_db_username}:${var.atlas_db_password}@${replace(mongodbatlas_cluster.main.connection_strings[0].standard_srv, "mongodb+srv://", "")}/${var.atlas_project_name}?retryWrites=true&w=majority"
}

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
