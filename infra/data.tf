# Look up the things bootstrap created
data "azurerm_resource_group" "app" {
  name = "rg-gatus-dev"
}

data "azurerm_container_registry" "this" {
  name                = var.acr_name
  resource_group_name = "rg-gatus-shared"
}

data "azurerm_user_assigned_identity" "pull" {
  name                = "id-gatus-pull"
  resource_group_name = "rg-gatus-shared"
}
