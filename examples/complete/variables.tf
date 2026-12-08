################################################################################
# Provider
################################################################################

variable "region" {
  type        = string
  default     = null
  description = "If specified, the AWS region to deploy to. Otherwise, the region used by the callee."
}

################################################################################
# Variables
################################################################################

variable "name" {
  type        = string
  default     = "module-template"
  description = "Name used to identify resources created by the module."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags applied to all resources created by the module."
}
