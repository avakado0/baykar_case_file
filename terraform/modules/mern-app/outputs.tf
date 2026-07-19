output "ingress_name" {
  value = var.create_ingress ? kubernetes_ingress_v1.main[0].metadata[0].name : null
}

output "backend_service_name" {
  value = kubernetes_service.backend.metadata[0].name
}

output "frontend_service_name" {
  value = kubernetes_service.frontend.metadata[0].name
}
