output "app_url" {
  description = "Public URL of the application"
  value       = "http://${azurerm_public_ip.ingress.ip_address}"
}

output "acr_login_server" {
  description = "Container registry"
  value       = azurerm_container_registry.main.login_server
}

output "key_vault" {
  description = "Secret manager"
  value       = azurerm_key_vault.main.name
}

output "ci_client_id" {
  description = "Client ID for the GitHub Actions OIDC login"
  value       = azurerm_user_assigned_identity.ci.client_id
}

output "log_workspace" {
  description = "Log Analytics workspace name"
  value       = azurerm_log_analytics_workspace.main.name
}
