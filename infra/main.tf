terraform {
  required_version = ">= 1.9"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.0" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
    tls     = { source = "hashicorp/tls", version = "~> 4.0" }
  }
  # Remote state: the bucket is created once by ops/bootstrap-state.sh
  backend "azurerm" {
    resource_group_name  = "dv-yerassyl-amangeldi-5539-tfstate-rg"
    storage_account_name = "dvyerassyl5539tf"
    container_name       = "tfstate"
    key                  = "platform.tfstate"
  }
}

provider "azurerm" {
  subscription_id = var.subscription_id
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}

data "azurerm_client_config" "me" {}

resource "azurerm_resource_group" "main" {
  name     = "${var.prefix}-rg"
  location = var.location
}

# Identity of both VMs (no cloud keys anywhere)
resource "azurerm_user_assigned_identity" "nodes" {
  name                = "${var.prefix}-nodes-id"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
}

# Identity of GitHub Actions (OIDC, no stored secrets)
resource "azurerm_user_assigned_identity" "ci" {
  name                = "${var.prefix}-ci-id"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
}

resource "azurerm_federated_identity_credential" "ci" {
  for_each = {
    main = "ref:refs/heads/main"
    prod = "environment:prod"
  }
  name                      = "${var.prefix}-github-${each.key}"
  user_assigned_identity_id = azurerm_user_assigned_identity.ci.id
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = "https://token.actions.githubusercontent.com"
  subject                   = "${var.github_subject_prefix}:${each.value}"
}
