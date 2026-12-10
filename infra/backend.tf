terraform {
  backend "azurerm" {
    resource_group_name  = "rg-gatus-shared"
    storage_account_name = "stgatustfhaashim"
    container_name       = "tfstate"
    key                  = "gatus.terraform.tfstate"
    use_azuread_auth     = true
  }
}
