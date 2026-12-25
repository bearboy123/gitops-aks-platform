variable "workspace_name" {
  type        = string
  description = "Name of the Log Analytics workspace (4-63 letters, digits, or internal hyphens)."

  validation {
    condition     = length(var.workspace_name) >= 4 && length(var.workspace_name) <= 63 && can(regex("^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])$", var.workspace_name))
    error_message = "workspace_name must be 4-63 characters, begin and end with a letter or digit, and contain only letters, digits, or hyphens."
  }
}

variable "location" {
  type        = string
  description = "Azure region for the Log Analytics workspace."
}

variable "resource_group_name" {
  type        = string
  description = "Resource group that contains the Log Analytics workspace."
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to the Log Analytics workspace."
  default     = {}
}
