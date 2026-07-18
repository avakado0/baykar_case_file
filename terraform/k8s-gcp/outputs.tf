output "ingress_name" {
  value = module.mern_app.ingress_name
}

output "note" {
  value = "GCE Ingress provisioning takes a few minutes after apply. Run `kubectl get ingress main` to get the external IP once ADDRESS is populated."
}
