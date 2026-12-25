variable "name_prefix" {
  type        = string
  description = "Prefix for network resource names, for example gitops-aks-dev."
}

variable "location" {
  type        = string
  description = "Azure region for the network resources."
}

variable "resource_group_name" {
  type        = string
  description = "Existing resource group that holds the network resources."
}

variable "address_space" {
  type        = list(string)
  description = "Address space of the virtual network."
  default     = ["10.20.0.0/16"]

  validation {
    condition     = length(var.address_space) > 0 && alltrue([for cidr in var.address_space : can(cidrhost(cidr, 0))])
    error_message = "address_space must contain at least one valid CIDR block."
  }
}

variable "aks_subnet_cidr" {
  type        = string
  description = "CIDR for the AKS node subnet."
  default     = "10.20.0.0/22"

  validation {
    condition     = can(cidrhost(var.aks_subnet_cidr, 0))
    error_message = "aks_subnet_cidr must be a valid CIDR block."
  }
}

variable "services_subnet_cidr" {
  type        = string
  description = "CIDR for the services subnet."
  default     = "10.20.4.0/24"

  validation {
    condition     = can(cidrhost(var.services_subnet_cidr, 0))
    error_message = "services_subnet_cidr must be a valid CIDR block."
  }
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to every resource that supports tags."
  default     = {}
}
