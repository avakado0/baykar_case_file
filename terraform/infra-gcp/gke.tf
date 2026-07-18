resource "google_container_cluster" "autopilot" {
  name     = "baykar-case-cluster"
  location = var.gcp_region

  enable_autopilot    = true
  deletion_protection = false

  depends_on = [google_project_service.required]
}
