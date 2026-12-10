output "app_url" {
  value       = "https://${local.fqdn}"
  description = "Public URL"
}

output "container_app_fqdn" {
  value       = module.container_app.fqdn
  description = "Direct Azure URL of the app"
}
