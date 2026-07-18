output "gke_cluster_name" {
  value = google_container_cluster.autopilot.name
}

output "gke_cluster_endpoint" {
  value = google_container_cluster.autopilot.endpoint
}

output "gke_cluster_ca_certificate" {
  value     = google_container_cluster.autopilot.master_auth[0].cluster_ca_certificate
  sensitive = true
}

output "gke_location" {
  value = google_container_cluster.autopilot.location
}

output "artifact_registry_repo_url" {
  value = "${var.gcp_region}-docker.pkg.dev/${var.gcp_project_id}/${google_artifact_registry_repository.mern_app.repository_id}"
}

output "wif_provider_name" {
  value = google_iam_workload_identity_pool_provider.github.name
}

output "github_actions_service_account_email" {
  value = google_service_account.github_actions.email
}

output "atlas_uri_secret_id" {
  value = google_secret_manager_secret.atlas_uri.secret_id
}

output "webhook_url_secret_id" {
  value = google_secret_manager_secret.webhook_url.secret_id
}
