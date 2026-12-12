variable "region" {
  description = "Region to deploy into. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

variable "model_agreements" {
  description = "Marketplace models to accept the offer for, keyed by model ID. **Each entry accepts the model provider's legal and pricing terms on behalf of the account**"
  type = map(object({
    offer_type = optional(string, "PUBLIC")
  }))
  default = {}
}

variable "use_case_for_model_access" {
  description = "Answers for the Anthropic first-time-use form. **Setting this submits company details to Anthropic and accepts their terms. The submission cannot be changed or deleted**"
  type = object({
    company_name          = string
    company_website       = string
    intended_users        = string
    industry_option       = string
    other_industry_option = optional(string, "")
    use_cases             = string
  })
  default = null
}
