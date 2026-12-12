variable "region" {
  description = "Region to deploy into. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

variable "guardrail_profile_id" {
  description = "Guardrail profile for the STANDARD tier guardrail. Use the profile for your Region's geography, for example `us.guardrail.v1:0` or `eu.guardrail.v1:0`"
  type        = string
  default     = "us.guardrail.v1:0"
}

variable "enforce_guardrail_account_wide" {
  description = "Whether to enforce the STANDARD tier guardrail on every model invocation in the account and Region"
  type        = bool
  default     = false
}

variable "shared_account_ids" {
  description = "AWS account IDs to share the guardrail with through a resource policy"
  type        = list(string)
  default     = []
}
