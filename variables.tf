################################################################################
# Variables
################################################################################

variable "name" {
  type        = string
  description = "Name used to identify resources created by this module."

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.name))
    error_message = "The name must be 3-63 characters of lowercase letters, numbers and hyphens, and must start and end with a letter or number."
  }
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags applied to all resources created by this module."
}
