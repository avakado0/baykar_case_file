terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
  }

  # Bucket passed at init time via -backend-config="bucket=..." (see
  # deploy.yml and README) — CI runs on a fresh runner each time, so state
  # must live outside the ephemeral local filesystem or every apply starts
  # from zero and collides with resources the last run already created.
  backend "gcs" {
    prefix = "k8s-gcp"
  }
}

provider "google" {
  project = var.gcp_project_id
  region  = var.gcp_region
}

data "google_client_config" "default" {}

data "google_container_cluster" "autopilot" {
  name     = var.gke_cluster_name
  location = var.gke_location
}

provider "kubernetes" {
  host                   = "https://${data.google_container_cluster.autopilot.endpoint}"
  token                  = data.google_client_config.default.access_token
  cluster_ca_certificate = base64decode(data.google_container_cluster.autopilot.master_auth[0].cluster_ca_certificate)
}
