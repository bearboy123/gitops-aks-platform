variable "name_prefix" {
  type        = string
  description = "Prefix used to name the AKS cluster and DNS prefix."

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*[a-z0-9]$", var.name_prefix)) && length(var.name_prefix) <= 48
    error_message = "name_prefix must be lowercase alphanumeric with optional internal hyphens and no more than 48 characters."
  }
}

variable "location" {
  type        = string
  description = "Azure region for the AKS cluster."
}

variable "kubernetes_version" {
  type        = string
  description = "AKS Kubernetes minor version."
}

variable "resource_group_name" {
  type        = string
  description = "Resource group that contains the AKS cluster."
}

variable "aks_subnet_id" {
  type        = string
  description = "ID of the subnet used by the AKS node pool."
}

variable "log_analytics_workspace_id" {
  type        = string
  description = "Resource ID of the Log Analytics workspace used by the OMS agent."
}

variable "node_vm_size" {
  type        = string
  description = "VM size for the AKS system node pool."
  default     = "Standard_D2s_v5"
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to the AKS cluster."
  default     = {}
}
