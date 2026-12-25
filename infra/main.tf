provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "main" {
  name     = "rg-gitops-aks-${var.environment}"
  location = var.location
  tags     = var.tags
}

module "network" {
  source              = "./modules/network"
  name_prefix         = "gitops-aks-${var.environment}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = var.tags
}

module "monitoring" {
  source              = "./modules/monitoring"
  workspace_name      = "law-gitops-aks-${var.environment}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = var.tags
}

module "aks" {
  source                     = "./modules/aks"
  name_prefix                = "gitops-aks-${var.environment}"
  location                   = var.location
  kubernetes_version         = var.kubernetes_version
  resource_group_name        = azurerm_resource_group.main.name
  aks_subnet_id              = module.network.aks_subnet_id
  log_analytics_workspace_id = module.monitoring.workspace_id
  tags                       = var.tags
}

module "acr" {
  source                     = "./modules/acr"
  registry_name              = var.acr_name
  location                   = var.location
  resource_group_name        = azurerm_resource_group.main.name
  kubelet_identity_object_id = module.aks.kubelet_identity_object_id
  tags                       = var.tags
}
