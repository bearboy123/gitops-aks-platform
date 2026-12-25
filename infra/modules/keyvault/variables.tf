variable "vault_name" {
  type        = string
  description = "Globally unique Key Vault name (3-24 lowercase letters, digits, or hyphens)."

  validation {
    condition     = length(var.vault_name) >= 3 && length(var.vault_name) <= 24 && can(regex("^[a-z][a-z0-9-]*[a-z0-9]$", var.vault_name))
    error_message = "vault_name must be 3-24 characters, start with a lowercase letter, end with a lowercase letter or digit, and contain only lowercase letters, digits, or hyphens."
  }
}

variable "location" {
  type        = string
  description = "Azure region for the Key Vault."
}

variable "resource_group_name" {
  type        = string
  description = "Resource group that contains the Key Vault."
}

variable "principal_id" {
  type        = string
  description = "Object ID of the principal granted Key Vault Secrets User."
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to the Key Vault."
  default     = {}
}
