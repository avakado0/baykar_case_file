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

variable "atlas_org_id" {
  description = "Existing MongoDB Atlas organization ID"
  type        = string
}

variable "atlas_public_key" {
  description = "MongoDB Atlas API public key"
  type        = string
}

variable "atlas_private_key" {
  description = "MongoDB Atlas API private key"
  type        = string
  sensitive   = true
}

variable "atlas_project_name" {
  description = "Name for the new Atlas project created under the org"
  type        = string
  default     = "baykar-case-phase2"
}

variable "atlas_db_username" {
  description = "Database user created in the Atlas cluster for the backend to connect as"
  type        = string
  default     = "mern-backend"
}

variable "atlas_db_password" {
  description = "Password for the Atlas database user"
  type        = string
  sensitive   = true
}

variable "webhook_url" {
  description = "Discord/Slack webhook URL for ETL failure alerts, stored in Secret Manager"
  type        = string
  sensitive   = true
}
