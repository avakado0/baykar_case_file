data "google_secret_manager_secret_version" "webhook_url" {
  secret = var.webhook_url_secret_id
}
