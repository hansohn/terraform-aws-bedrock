################################################################################
# Logging Configuration
################################################################################

output "region" {
  description = "Region the model invocation logging configuration applies to. The configuration is a per-account, per-Region singleton"
  value       = try(aws_bedrock_model_invocation_logging_configuration.this[0].region, null)
}

################################################################################
# S3 Bucket Policy
################################################################################

output "s3_bucket_policy" {
  description = "Bucket policy that lets Bedrock write invocation logs to `s3_config.bucket_name`. Set `attach_s3_bucket_policy`, or attach it in an earlier apply: Bedrock checks write access when logging is enabled"
  value       = try(data.aws_iam_policy_document.s3[0].json, null)
}

output "large_data_s3_bucket_policy" {
  description = "Bucket policy that lets Bedrock write large CloudWatch payloads to `cloudwatch_config.large_data_delivery_s3_config.bucket_name`. Not needed when that bucket is `s3_config.bucket_name`, because `s3_bucket_policy` already covers it. The module attaches it with `attach_s3_bucket_policy` only when `s3_config` is not set; otherwise attach it in an earlier apply"
  value       = try(data.aws_iam_policy_document.large_data[0].json, null)
}

output "kms_key_statements" {
  description = "KMS key policy statements that let Bedrock (S3 SSE-KMS) and CloudWatch Logs (log group encryption) use a customer managed key, in the shape the `terraform-aws-modules/kms` module's `key_statements` input takes"
  value = concat(
    local.enable_s3 || local.large_data_config != null ? [
      {
        sid       = "AmazonBedrockInvocationLogsS3"
        actions   = ["kms:GenerateDataKey"]
        resources = ["*"]
        principals = [
          { type = "Service", identifiers = ["bedrock.amazonaws.com"] },
        ]
        condition = local.bedrock_source_conditions
      },
    ] : [],
    local.enable_cloudwatch ? [
      {
        sid = "CloudWatchLogsInvocationLogs"
        actions = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*",
        ]
        resources = ["*"]
        principals = [
          { type = "Service", identifiers = ["logs.${local.region}.amazonaws.com"] },
        ]
        condition = [
          {
            test     = "ArnLike"
            variable = "kms:EncryptionContext:aws:logs:arn"
            values   = ["arn:${local.partition}:logs:${local.region}:${local.account_id}:log-group:${local.log_group_name}"]
          },
        ]
      },
    ] : [],
  )
}

################################################################################
# CloudWatch Log Group
################################################################################

output "cloudwatch_log_group_name" {
  description = "Name of the CloudWatch log group receiving invocation logs"
  # From the resource when the module creates it, so consumers wait for the log group.
  value = local.create_cloudwatch_log_group ? try(aws_cloudwatch_log_group.this[0].name, null) : (local.enable_cloudwatch ? local.log_group_name : null)
}

output "cloudwatch_log_group_arn" {
  description = "ARN of the CloudWatch log group created by the module"
  value       = try(aws_cloudwatch_log_group.this[0].arn, null)
}

################################################################################
# IAM Role
################################################################################

output "iam_role_name" {
  description = "Name of the IAM role Bedrock assumes to write to CloudWatch Logs"
  value       = try(aws_iam_role.this[0].name, null)
}

output "iam_role_arn" {
  description = "ARN of the IAM role Bedrock assumes to write to CloudWatch Logs"
  value       = local.create_iam_role ? try(aws_iam_role.this[0].arn, null) : (local.enable_cloudwatch ? var.cloudwatch_config.role_arn : null)
}

output "iam_role_unique_id" {
  description = "Stable and unique string identifying the IAM role"
  value       = try(aws_iam_role.this[0].unique_id, null)
}
