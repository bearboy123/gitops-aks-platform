variable "location" {
  type        = string
  description = "Azure region for all resources, for example westeurope."
}

variable "kubernetes_version" {
  type        = string
  description = "AKS Kubernetes minor version, pinned per environment."
}

variable "environment" {
  type        = string
  description = "Deployment environment: dev or prod."

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be either dev or prod."
  }
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to every resource."
  default     = {}
}

variable "acr_name" {
  type        = string
  description = "Globally unique Azure Container Registry name (5-50 lowercase letters and digits)."

  validation {
    condition     = length(var.acr_name) >= 5 && length(var.acr_name) <= 50 && can(regex("^[a-z0-9]+$", var.acr_name))
    error_message = "acr_name must be 5-50 characters and contain only lowercase letters and digits."
  }
}
