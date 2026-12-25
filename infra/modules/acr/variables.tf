variable "registry_name" {
  type        = string
  description = "Globally unique Azure Container Registry name (5-50 lowercase letters and digits)."

  validation {
    condition     = length(var.registry_name) >= 5 && length(var.registry_name) <= 50 && can(regex("^[a-z0-9]+$", var.registry_name))
    error_message = "registry_name must be 5-50 characters and contain only lowercase letters and digits."
  }
}

variable "location" {
  type        = string
  description = "Azure region for the container registry."
}

variable "resource_group_name" {
  type        = string
  description = "Resource group that contains the container registry."
}

variable "kubelet_identity_object_id" {
  type        = string
  description = "Object ID of the AKS kubelet managed identity granted AcrPull."
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to the container registry."
  default     = {}
}
