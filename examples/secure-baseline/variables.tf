variable "region" {
  description = "Region to deploy into. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

variable "inference_profile_id" {
  description = "ID of a system-defined inference profile to build the application profile from. List the profiles available in your Region with `aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED`"
  type        = string
}

variable "guardrail_profile_id" {
  description = "Guardrail profile for cross-Region guardrail evaluation, which the `STANDARD` tier requires. Use the profile for your Region's geography, for example `us.guardrail.v1:0` or `eu.guardrail.v1:0`"
  type        = string
  default     = "us.guardrail.v1:0"
}

variable "enforce_guardrail_account_wide" {
  description = "Whether to enforce the guardrail on every model invocation in the account and Region, not only on callers using the consumer policy"
  type        = bool
  default     = false
}

variable "log_retention_in_days" {
  description = "Days to keep invocation logs in S3 and CloudWatch Logs"
  type        = number
  default     = 365
}

variable "cost_center" {
  description = "Cost center tag on the inference profile, for cost allocation"
  type        = string
  default     = "platform"
}

variable "vpc_id" {
  description = "ID of the VPC to create Bedrock interface endpoints in. No endpoints are created when `null`"
  type        = string
  default     = null
}

variable "private_subnet_ids" {
  description = "Subnets for the Bedrock interface endpoints"
  type        = list(string)
  default     = []
}

variable "vpc_cidr_blocks" {
  description = "CIDR blocks allowed to reach the Bedrock interface endpoints over HTTPS"
  type        = list(string)
  default     = []
}
