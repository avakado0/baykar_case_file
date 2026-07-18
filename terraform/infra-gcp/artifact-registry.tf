resource "google_artifact_registry_repository" "mern_app" {
  location      = var.gcp_region
  repository_id = "baykar-case"
  format        = "DOCKER"
  description   = "Backend, frontend, and ETL images for the Baykar case Phase 2 deployment"

  depends_on = [google_project_service.required]
}
