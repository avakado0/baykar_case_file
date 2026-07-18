resource "mongodbatlas_project" "main" {
  name   = var.atlas_project_name
  org_id = var.atlas_org_id
}

resource "mongodbatlas_cluster" "main" {
  project_id = mongodbatlas_project.main.id
  name       = "mern-app-cluster"

  provider_name                = "TENANT"
  backing_provider_name        = "GCP"
  provider_instance_size_name  = "M0"
  provider_region_name         = "WESTERN_EUROPE"
}

resource "mongodbatlas_database_user" "backend" {
  username           = var.atlas_db_username
  password           = var.atlas_db_password
  project_id         = mongodbatlas_project.main.id
  auth_database_name = "admin"

  roles {
    role_name     = "readWrite"
    database_name = var.atlas_project_name
  }
}

resource "mongodbatlas_project_ip_access_list" "allow_all" {
  project_id = mongodbatlas_project.main.id
  cidr_block = "0.0.0.0/0"
  comment    = "GKE Autopilot pod egress IPs are not static/predictable; see docs/adr/0001 for the tightening follow-up"
}
