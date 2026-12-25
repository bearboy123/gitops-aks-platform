output "vnet_id" {
  description = "ID of the virtual network."
  value       = azurerm_virtual_network.main.id
}

output "aks_subnet_id" {
  description = "ID of the AKS node subnet."
  value       = azurerm_subnet.aks.id
}

output "services_subnet_id" {
  description = "ID of the services subnet."
  value       = azurerm_subnet.services.id
}
