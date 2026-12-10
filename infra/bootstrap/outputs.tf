output "name_servers" {
  value       = azurerm_dns_zone.labs.name_servers
  description = "Add these as NS records in Route 53"
}

output "acr_login_server" {
  value       = azurerm_container_registry.this.login_server
  description = "Registry address"
}

output "push_client_id" {
  value       = azurerm_user_assigned_identity.push.client_id
  description = "GitHub variable AZURE_PUSH_CLIENT_ID"
}

output "terraform_client_id" {
  value       = azurerm_user_assigned_identity.terraform.client_id
  description = "GitHub variable AZURE_TF_CLIENT_ID"
}

output "tenant_id" {
  value       = data.azurerm_client_config.current.tenant_id
  description = "GitHub variable AZURE_TENANT_ID"
}
