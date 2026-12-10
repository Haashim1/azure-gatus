# Points your name at Front Door
resource "azurerm_dns_cname_record" "this" {
  name                = var.record_name
  zone_name           = var.zone_name
  resource_group_name = var.resource_group_name
  ttl                 = 300
  record              = var.target_host_name
}

# Proves you own the name, so Azure can issue the certificate
resource "azurerm_dns_txt_record" "validation" {
  name                = "_dnsauth.${var.record_name}"
  zone_name           = var.zone_name
  resource_group_name = var.resource_group_name
  ttl                 = 300

  record {
    value = var.validation_token
  }
}
