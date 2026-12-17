resource "azurerm_container_registry" "main" {
  name                = "dvyerassylamangeldi5539acr" # ACR names allow no hyphens
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "Basic"
  admin_enabled       = false
}

resource "azurerm_storage_account" "main" {
  name                            = "dvyerassyl5539st"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
}

resource "azurerm_storage_container" "main" {
  for_each           = toset(["attachments", "backups"])
  name               = each.key
  storage_account_id = azurerm_storage_account.main.id
}

resource "azurerm_storage_management_policy" "main" {
  storage_account_id = azurerm_storage_account.main.id
  rule {
    name    = "${var.prefix}-expire-backups"
    enabled = true
    filters {
      prefix_match = ["backups/"]
      blob_types   = ["blockBlob"]
    }
    actions {
      base_blob {
        delete_after_days_since_modification_greater_than = var.backup_retention_days
      }
    }
  }
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "${var.prefix}-logs"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 1
}

resource "azurerm_key_vault" "main" {
  name                       = "${var.short_prefix}-kv"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = var.location
  tenant_id                  = data.azurerm_client_config.me.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
}

# Placeholders only. Real values are written by ops/init-secrets.sh.
resource "azurerm_key_vault_secret" "placeholder" {
  for_each = toset([
    "secret-key", "mysql-root-password", "db-admin-password", "db-app-rw-password",
    "db-app-ro-password", "db-exporter-password", "clickhouse-password", "grafana-password",
    "log-workspace-key",
  ])
  name         = each.key
  value        = "placeholder"
  key_vault_id = azurerm_key_vault.main.id
  lifecycle {
    ignore_changes = [value, tags] # set by ops/init-secrets.sh
  }
  depends_on = [azurerm_role_assignment.me_secrets]
}

resource "azurerm_role_assignment" "me_secrets" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.me.object_id
}

resource "azurerm_role_assignment" "nodes" {
  for_each = {
    AcrPull                         = azurerm_container_registry.main.id
    "Key Vault Secrets User"        = azurerm_key_vault.main.id
    "Storage Blob Data Contributor" = azurerm_storage_account.main.id
  }
  scope                = each.value
  role_definition_name = each.key
  principal_id         = azurerm_user_assigned_identity.nodes.principal_id
}

resource "azurerm_role_assignment" "ci_push" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPush"
  principal_id         = azurerm_user_assigned_identity.ci.principal_id
}

resource "azurerm_role_assignment" "ci_deploy" {
  scope                = azurerm_linux_virtual_machine.node["server"].id
  role_definition_name = "Virtual Machine Contributor"
  principal_id         = azurerm_user_assigned_identity.ci.principal_id
}
