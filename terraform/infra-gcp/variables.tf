variable "gcp_project_id" {
  description = "Existing GCP project ID"
  type        = string
}

variable "gcp_region" {
  description = "GCP region for GKE Autopilot cluster and Artifact Registry"
  type        = string
  default     = "europe-west1"
}

variable "github_repo" {
  description = "GitHub repo as owner/name, used to scope the Workload Identity Federation trust condition"
  type        = string
}

variable "webhook_url" {
  description = "Discord/Slack webhook URL for ETL failure alerts, stored in Secret Manager"
  type        = string
  sensitive   = true
}
