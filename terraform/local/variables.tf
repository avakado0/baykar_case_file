variable "namespace" {
  description = "Kubernetes namespace"
  type        = string
  default     = "default"
}

variable "mongo_image" {
  description = "MongoDB Docker image"
  type        = string
  default     = "mongo:latest"
}

variable "backend_image" {
  description = "Backend Docker image"
  type        = string
  default     = "mern-backend"
}

variable "frontend_image" {
  description = "Frontend Docker image"
  type        = string
  default     = "mern-client"
}

variable "etl_image" {
  description = "ETL Docker image"
  type        = string
  default     = "etl-script"
}

variable "mongo_db_name" {
  description = "MongoDB database name"
  type        = string
  default     = "sample_training"
}

variable "mongo_uri" {
  description = "MongoDB connection URI"
  type        = string
  default     = "mongodb://mongo:27017"
  sensitive   = true
}

variable "webhook_url" {
  description = "Discord/Slack webhook URL for ETL failure alerts"
  type        = string
  default     = ""
  sensitive   = true
}
