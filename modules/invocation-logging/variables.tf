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
  description = "A map of tags to add to all resources"
  type        = map(string)
  default     = {}
}

################################################################################
# Logging Configuration
################################################################################

variable "text_data_delivery_enabled" {
  description = "Whether text prompts and responses are logged. Defaults to `true`"
  type        = bool
  default     = null
}

variable "image_data_delivery_enabled" {
  description = "Whether image data is logged. Defaults to `true`"
  type        = bool
  default     = null
}

variable "embedding_data_delivery_enabled" {
  description = "Whether embeddings are logged. Defaults to `true`"
  type        = bool
  default     = null
}

variable "video_data_delivery_enabled" {
  description = "Whether video data is logged. Defaults to `true`"
  type        = bool
  default     = null
}

variable "s3_config" {
  description = "Delivers invocation logs to an existing S3 bucket in the same account and Region. The bucket must have ACLs disabled and a policy that lets Bedrock write to it (see `attach_s3_bucket_policy` and the `s3_bucket_policy` and `large_data_s3_bucket_policy` outputs)"
  type = object({
    bucket_name = string
    key_prefix  = optional(string)
  })
  default = null

  validation {
    condition     = !var.create || var.s3_config != null || var.cloudwatch_config != null
    error_message = "At least one of `s3_config` or `cloudwatch_config` is required when `create` is `true`."
  }
}

variable "cloudwatch_config" {
  description = "Delivers invocation logs to CloudWatch Logs. `log_group_name` and `role_arn` are only used when the module does not create them (`create_cloudwatch_log_group`, `create_iam_role`). Bodies over 100 KB go to `large_data_delivery_s3_config` when set"
  type = object({
    log_group_name = optional(string)
    role_arn       = optional(string)
    large_data_delivery_s3_config = optional(object({
      bucket_name = string
      key_prefix  = optional(string)
    }))
  })
  default = null

  validation {
    condition     = var.cloudwatch_config == null || var.create_cloudwatch_log_group || try(var.cloudwatch_config.log_group_name != null, false)
    error_message = "`cloudwatch_config.log_group_name` is required when `create_cloudwatch_log_group` is `false`."
  }

  validation {
    condition     = var.cloudwatch_config == null || var.create_iam_role || try(var.cloudwatch_config.role_arn != null, false)
    error_message = "`cloudwatch_config.role_arn` is required when `create_iam_role` is `false`."
  }
}

################################################################################
# S3 Bucket Policy
################################################################################

variable "attach_s3_bucket_policy" {
  description = "Determines whether the module attaches the generated bucket policy before it enables logging. It attaches `s3_bucket_policy` to `s3_config.bucket_name` (which also covers large data in the same bucket), or `large_data_s3_bucket_policy` to the large data bucket when `s3_config` is not set. This replaces any existing bucket policy, so merge other statements in with `source_s3_bucket_policy_documents`. Bedrock checks write access when logging is enabled, so a policy the module does not attach must be attached in an earlier apply"
  type        = bool
  default     = false
}

variable "source_s3_bucket_policy_documents" {
  description = "List of IAM policy documents merged into every generated bucket policy, for example a TLS-only deny. Statements must have unique `sid`s"
  type        = list(string)
  default     = []
}

variable "override_s3_bucket_policy_documents" {
  description = "List of IAM policy documents merged into every generated bucket policy. Statements with non-blank `sid`s override statements with the same `sid`"
  type        = list(string)
  default     = []
}

################################################################################
# CloudWatch Log Group
################################################################################

variable "create_cloudwatch_log_group" {
  description = "Determines whether a CloudWatch log group is created when `cloudwatch_config` is set"
  type        = bool
  default     = true
}

variable "cloudwatch_log_group_name" {
  description = "Name of the CloudWatch log group to create"
  type        = string
  default     = "/aws/bedrock/model-invocations"
}

variable "cloudwatch_log_group_retention_in_days" {
  description = "Number of days to retain invocation logs. Logs contain full prompts and responses, so set this to match your data retention policy"
  type        = number
  default     = 90
}

variable "cloudwatch_log_group_kms_key_id" {
  description = "ARN of the KMS key used to encrypt the log group. The key policy must allow CloudWatch Logs to use it (see the `kms_key_statements` output)"
  type        = string
  default     = null
}

variable "cloudwatch_log_group_class" {
  description = "Log class of the log group. Valid values are `STANDARD` and `INFREQUENT_ACCESS`"
  type        = string
  default     = null
}

variable "cloudwatch_log_group_tags" {
  description = "A map of additional tags to add to the CloudWatch log group"
  type        = map(string)
  default     = {}
}

################################################################################
# IAM Role
################################################################################

variable "create_iam_role" {
  description = "Determines whether the IAM role Bedrock assumes to write to CloudWatch Logs is created when `cloudwatch_config` is set"
  type        = bool
  default     = true
}

variable "iam_role_name" {
  description = "Name to use on the IAM role"
  type        = string
  default     = "bedrock-invocation-logging"
}

variable "iam_role_use_name_prefix" {
  description = "Determines whether the IAM role name (`iam_role_name`) is used as a prefix"
  type        = bool
  default     = true
}

variable "iam_role_path" {
  description = "Path of the IAM role"
  type        = string
  default     = null
}

variable "iam_role_description" {
  description = "Description of the IAM role"
  type        = string
  default     = "Allows Amazon Bedrock to deliver model invocation logs to CloudWatch Logs"
}

variable "iam_role_permissions_boundary" {
  description = "ARN of the policy that is used to set the permissions boundary for the IAM role"
  type        = string
  default     = null
}

variable "iam_role_tags" {
  description = "A map of additional tags to add to the IAM role"
  type        = map(string)
  default     = {}
}
