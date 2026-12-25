output "registry_id" {
  description = "ID of the Azure Container Registry."
  value       = azurerm_container_registry.main.id
}

output "login_server" {
  description = "Login server hostname of the Azure Container Registry."
  value       = azurerm_container_registry.main.login_server
}
