variable "region" {
  description = "Region to deploy into. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

variable "inference_profile_id" {
  description = "ID of a system-defined inference profile to build the application profile from. List the profiles available in your Region with `aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED`"
  type        = string
}
