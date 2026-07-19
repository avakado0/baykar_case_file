variable "namespace" {
  description = "Kubernetes namespace"
  type        = string
  default     = "default"
}

variable "backend_image" {
  description = "Backend Docker image (registry-qualified for cloud, local tag for minikube)"
  type        = string
}

variable "frontend_image" {
  description = "Frontend Docker image (registry-qualified for cloud, local tag for minikube)"
  type        = string
}

variable "etl_image" {
  description = "ETL Docker image (registry-qualified for cloud, local tag for minikube)"
  type        = string
}

variable "image_pull_policy" {
  description = "Never for minikube (local daemon), IfNotPresent for cloud registries"
  type        = string
  default     = "IfNotPresent"
}

variable "ingress_class_name" {
  description = "nginx for minikube addon"
  type        = string
  default     = "nginx"
}

variable "create_ingress" {
  description = "Create a path-routed Ingress (minikube's nginx addon). Cloud path uses direct LoadBalancer Services instead — see docs/adr/0003."
  type        = bool
  default     = true
}

variable "frontend_service_type" {
  type    = string
  default = "ClusterIP"
}

variable "backend_service_type" {
  type    = string
  default = "ClusterIP"
}

variable "mongo_uri" {
  description = "MongoDB connection URI (self-hosted for local, Atlas for cloud)"
  type        = string
  sensitive   = true
}

variable "webhook_url" {
  description = "Discord/Slack webhook URL for ETL failure alerts"
  type        = string
  default     = ""
  sensitive   = true
}

variable "backend_replicas" {
  description = "Baseline backend replica count (HPA scales above this when enabled)"
  type        = number
  default     = 2
}

variable "frontend_replicas" {
  description = "Baseline frontend replica count (HPA scales above this when enabled)"
  type        = number
  default     = 2
}

variable "hpa_enabled" {
  description = "Whether to create HorizontalPodAutoscalers for backend/frontend"
  type        = bool
  default     = true
}

variable "hpa_min_replicas" {
  type    = number
  default = 1
}

variable "hpa_max_replicas" {
  type    = number
  default = 3
}

variable "hpa_target_cpu_percent" {
  type    = number
  default = 70
}

variable "etl_schedule" {
  description = "Cron schedule for the ETL CronJob"
  type        = string
  default     = "0 * * * *"
}
