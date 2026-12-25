variable "create" {
  description = "Determines whether resources will be created (affects all resources)"
  type        = bool
  default     = true
}

variable "region" {
  description = "Region where the resource(s) will be managed. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

################################################################################
# Foundation Model Agreements
################################################################################

variable "model_agreements" {
  description = "Marketplace models to accept the offer for, keyed by model ID (for example `cohere.command-r-plus-v1:0`). **Each entry accepts the model provider's legal and pricing terms on behalf of the account.** `offer_type` defaults to `PUBLIC`"
  type = map(object({
    offer_type = optional(string, "PUBLIC")
  }))
  default = {}
}

################################################################################
# Use Case For Model Access
################################################################################

variable "create_use_case_for_model_access" {
  description = "Determines whether the Anthropic first-time-use form is submitted for the account. **This submits company details to Anthropic and accepts their terms.** It cannot be changed or deleted afterwards: `terraform destroy` only removes it from state"
  type        = bool
  default     = false
}

variable "use_case_for_model_access" {
  description = "Answers for the Anthropic first-time-use form"
  type = object({
    company_name          = string
    company_website       = string
    intended_users        = string
    industry_option       = string
    other_industry_option = optional(string, "")
    use_cases             = string
  })
  default = null

  validation {
    condition     = !var.create_use_case_for_model_access || var.use_case_for_model_access != null
    error_message = "`use_case_for_model_access` is required when `create_use_case_for_model_access` is `true`."
  }
}
