variable "region" {
  description = "Region to deploy into. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

variable "inference_profile_id" {
  description = "ID of a system-defined inference profile to build application profiles from. List the profiles available in your Region with `aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED`"
  type        = string
}

variable "foundation_model_arn" {
  description = "Foundation model ARN for a single-Region profile, for example `arn:aws:bedrock:us-east-1::foundation-model/<model-id>`. No single-Region profile is created when `null`"
  type        = string
  default     = null
}
