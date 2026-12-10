output "endpoint_host_name" {
  value       = azurerm_cdn_frontdoor_endpoint.this.host_name
  description = "Front Door hostname for the CNAME"
}

output "validation_token" {
  value       = azurerm_cdn_frontdoor_custom_domain.this.validation_token
  description = "Value for the _dnsauth TXT record"
}
