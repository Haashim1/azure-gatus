locals {
  name_prefix = "${var.project_name}-${var.environment}"
  fqdn        = "${var.subdomain_name}.${var.dns_zone_name}"
  tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Owner       = "Haashim"
  }
}
