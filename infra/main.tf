module "container_app" {
  source                = "./modules/container-app"
  name_prefix           = local.name_prefix
  resource_group_name   = data.azurerm_resource_group.app.name
  location              = data.azurerm_resource_group.app.location
  image                 = "${data.azurerm_container_registry.this.login_server}/${var.image_name}:${var.image_tag}"
  registry_server       = data.azurerm_container_registry.this.login_server
  pull_identity_id      = data.azurerm_user_assigned_identity.pull.id
  container_port        = var.container_port
  health_check_path     = var.health_check_path
  log_retention_in_days = var.log_retention_in_days
  tags                  = local.tags
}

module "front_door" {
  source              = "./modules/front-door"
  name_prefix         = local.name_prefix
  resource_group_name = data.azurerm_resource_group.app.name
  origin_host_name    = module.container_app.fqdn
  custom_domain       = local.fqdn
  health_check_path   = var.health_check_path
  tags                = local.tags
}

module "dns" {
  source              = "./modules/dns"
  zone_name           = var.dns_zone_name
  resource_group_name = "rg-gatus-shared"
  record_name         = var.subdomain_name
  target_host_name    = module.front_door.endpoint_host_name
  validation_token    = module.front_door.validation_token
}
