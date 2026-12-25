################################################################################
# Invocation Logging
################################################################################

output "region" {
  description = "Region the invocation logging configuration applies to"
  value       = module.invocation_logging.region
}

output "s3_bucket_policy" {
  description = "Bucket policy attached to the log bucket"
  value       = module.invocation_logging.s3_bucket_policy
}

output "cloudwatch_log_group_name" {
  description = "CloudWatch log group receiving invocation logs"
  value       = module.invocation_logging.cloudwatch_log_group_name
}

output "iam_role_arn" {
  description = "ARN of the role Bedrock assumes to write to CloudWatch Logs"
  value       = module.invocation_logging.iam_role_arn
}
