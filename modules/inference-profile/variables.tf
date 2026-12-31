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

variable "tags" {
  description = "A map of tags to add to all resources. Tags on the inference profile appear in cost allocation reports"
  type        = map(string)
  default     = {}
}

################################################################################
# Inference Profile
################################################################################

variable "name" {
  description = "Name of the application inference profile"
  type        = string
  default     = null

  validation {
    condition     = !var.create || var.name != null
    error_message = "`name` is required when `create` is `true`."
  }
}

variable "description" {
  description = "Description of the application inference profile"
  type        = string
  default     = null
}

variable "copy_from" {
  description = "Model the profile routes to: a foundation model ARN (single Region), a system-defined inference profile ARN (cross-Region), or a system-defined inference profile ID such as `us.anthropic.claude-sonnet-4-5-20250929-v1:0`, which is looked up in the profile's Region. The value must be known at plan time"
  type        = string
  default     = null

  validation {
    condition     = !var.create || var.copy_from != null
    error_message = "`copy_from` is required when `create` is `true`."
  }
}

variable "timeouts" {
  description = "Create, update and delete timeouts for the inference profile"
  type = object({
    create = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}

################################################################################
# Consumer Policy
################################################################################

variable "create_consumer_policy" {
  description = "Determines whether an IAM policy is created that lets callers invoke models only through this inference profile. The policy document is available as `consumer_policy_json` either way"
  type        = bool
  default     = false
}

variable "consumer_policy_name" {
  description = "Name of the consumer IAM policy. Defaults to `name`"
  type        = string
  default     = null
}

variable "consumer_policy_use_name_prefix" {
  description = "Determines whether the consumer IAM policy name is used as a prefix"
  type        = bool
  default     = true
}

variable "consumer_policy_path" {
  description = "Path of the consumer IAM policy"
  type        = string
  default     = null
}

variable "consumer_policy_description" {
  description = "Description of the consumer IAM policy"
  type        = string
  default     = null
}

variable "consumer_policy_actions" {
  description = "Invocation actions granted by the consumer policy. The defaults also cover the Converse and ConverseStream APIs"
  type        = list(string)
  default     = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
}

variable "consumer_policy_guardrail" {
  description = "Guardrail every invocation must apply. When set, the consumer policy only allows requests through this profile that specify this guardrail (and `version`, when given; `DRAFT` or `null` means the unqualified ARN) and denies all others, using the `bedrock:GuardrailIdentifier` condition key. Set `profile_arn` for a guardrail with `cross_region_config`, so callers can apply it in every destination Region. Set `kms_key_arn` when the guardrail is encrypted with a customer managed key, so callers can decrypt it. The `guardrail` module's `consumer_policy_guardrail` output sets all of these"
  type = object({
    arn         = string
    version     = optional(string)
    profile_arn = optional(string)
    kms_key_arn = optional(string)
  })
  default = null

  # A conditional, because Terraform before 1.12 evaluates both sides of `||`.
  validation {
    condition     = !var.create || (var.consumer_policy_guardrail == null ? true : var.consumer_policy_guardrail.arn != null)
    error_message = "`consumer_policy_guardrail.arn` must not be null. If the `guardrail` module has `create = false`, set `consumer_policy_guardrail` to `null` to remove the guardrail requirement."
  }
}

variable "source_consumer_policy_documents" {
  description = "List of IAM policy documents that are merged together into the consumer policy. Statements must have unique `sid`s"
  type        = list(string)
  default     = []
}

variable "override_consumer_policy_documents" {
  description = "List of IAM policy documents that are merged together into the consumer policy. Statements with non-blank `sid`s override statements with the same `sid`"
  type        = list(string)
  default     = []
}

variable "consumer_policy_tags" {
  description = "A map of additional tags to add to the consumer IAM policy"
  type        = map(string)
  default     = {}
}
