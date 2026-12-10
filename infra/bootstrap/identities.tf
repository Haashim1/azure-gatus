locals {
  issuer   = "https://token.actions.githubusercontent.com"
  audience = ["api://AzureADTokenExchange"]
}


resource "azurerm_user_assigned_identity" "pull" {
  name                = "id-gatus-pull"
  resource_group_name = azurerm_resource_group.shared.name
  location            = var.location
}

resource "azurerm_role_assignment" "pull" {
  scope                = azurerm_container_registry.this.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.pull.principal_id
}

resource "azurerm_user_assigned_identity" "push" {
  name                = "id-gatus-gh-push"
  resource_group_name = azurerm_resource_group.shared.name
  location            = var.location
}

resource "azurerm_federated_identity_credential" "push_main" {
  name                      = "github-main"
  user_assigned_identity_id = azurerm_user_assigned_identity.push.id
  issuer                    = local.issuer
  audience                  = local.audience
  subject                   = "${var.github_subject_prefix}:ref:refs/heads/main"
}

resource "azurerm_role_assignment" "push" {
  for_each             = toset(["AcrPush", "Reader"])
  scope                = azurerm_container_registry.this.id
  role_definition_name = each.value
  principal_id         = azurerm_user_assigned_identity.push.principal_id
}


resource "azurerm_user_assigned_identity" "terraform" {
  name                = "id-gatus-gh-terraform"
  resource_group_name = azurerm_resource_group.shared.name
  location            = var.location
}

resource "azurerm_federated_identity_credential" "tf_main" {
  name                      = "github-main"
  user_assigned_identity_id = azurerm_user_assigned_identity.terraform.id
  issuer                    = local.issuer
  audience                  = local.audience
  subject                   = "${var.github_subject_prefix}:ref:refs/heads/main"
}

resource "azurerm_federated_identity_credential" "tf_pr" {
  name                      = "github-pr"
  user_assigned_identity_id = azurerm_user_assigned_identity.terraform.id
  issuer                    = local.issuer
  audience                  = local.audience
  subject                   = "${var.github_subject_prefix}:pull_request"


  depends_on = [azurerm_federated_identity_credential.tf_main]
}


locals {
  terraform_roles = {
    app_rg   = { scope = azurerm_resource_group.app.id, role = "Contributor" }
    shared   = { scope = azurerm_resource_group.shared.id, role = "Reader" }
    state    = { scope = azurerm_storage_account.tfstate.id, role = "Storage Blob Data Contributor" }
    dns      = { scope = azurerm_dns_zone.labs.id, role = "DNS Zone Contributor" }
    acr      = { scope = azurerm_container_registry.this.id, role = "AcrPull" }
    identity = { scope = azurerm_user_assigned_identity.pull.id, role = "Managed Identity Operator" }
  }
}

resource "azurerm_role_assignment" "terraform" {
  for_each             = local.terraform_roles
  scope                = each.value.scope
  role_definition_name = each.value.role
  principal_id         = azurerm_user_assigned_identity.terraform.principal_id
}
