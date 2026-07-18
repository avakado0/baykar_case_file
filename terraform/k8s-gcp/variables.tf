variable "gcp_project_id" {
  description = "Same GCP project as terraform/infra-gcp"
  type        = string
}

variable "gcp_region" {
  type    = string
  default = "europe-west1"
}

variable "gke_cluster_name" {
  description = "Must match the cluster name created by terraform/infra-gcp"
  type        = string
  default     = "baykar-case-cluster"
}

variable "gke_location" {
  description = "Must match the location of the infra-gcp GKE Autopilot cluster (region for Autopilot)"
  type        = string
  default     = "europe-west1"
}

variable "artifact_registry_repo_url" {
  description = "Copy from `terraform -chdir=../infra-gcp output artifact_registry_repo_url` after infra-gcp apply"
  type        = string
}

variable "atlas_uri_secret_id" {
  description = "Copy from `terraform -chdir=../infra-gcp output atlas_uri_secret_id` (default matches infra-gcp's fixed secret_id)"
  type        = string
  default     = "mern-atlas-uri"
}

variable "webhook_url_secret_id" {
  description = "Copy from `terraform -chdir=../infra-gcp output webhook_url_secret_id` (default matches infra-gcp's fixed secret_id)"
  type        = string
  default     = "mern-webhook-url"
}

variable "image_tag" {
  description = "Tag pushed by ci.yml (git sha), used to pin which build this deploy applies"
  type        = string
  default     = "latest"
}
