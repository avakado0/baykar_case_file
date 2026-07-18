data "google_secret_manager_secret_version" "atlas_uri" {
  secret = var.atlas_uri_secret_id
}

data "google_secret_manager_secret_version" "webhook_url" {
  secret = var.webhook_url_secret_id
}
