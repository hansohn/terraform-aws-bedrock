################################################################################
# KMS
################################################################################

output "kms_key_arn" {
  description = "ARN of the KMS key encrypting invocation logs"
  value       = module.kms.key_arn
}

output "guardrail_kms_key_arn" {
  description = "ARN of the KMS key encrypting the guardrail"
  value       = module.guardrail_kms.key_arn
}

################################################################################
# Invocation Logging
################################################################################

output "invocation_log_bucket" {
  description = "S3 bucket receiving model invocation logs"
  value       = module.log_bucket.s3_bucket_id
}

output "invocation_log_group_name" {
  description = "CloudWatch log group receiving model invocation logs"
  value       = module.invocation_logging.cloudwatch_log_group_name
}

################################################################################
# Guardrail
################################################################################

output "guardrail_arn" {
  description = "ARN of the guardrail"
  value       = module.guardrail.guardrail_arn
}

output "guardrail_identifier" {
  description = "Guardrail ARN qualified with its published version"
  value       = module.guardrail.guardrail_identifier
}

################################################################################
# Inference Profile
################################################################################

output "inference_profile_arn" {
  description = "ARN of the application inference profile. Use it as the model ID"
  value       = module.inference_profile.arn
}

output "consumer_policy_arn" {
  description = "IAM policy to attach to callers. It only allows invocations through the inference profile that apply the guardrail"
  value       = module.inference_profile.consumer_policy_arn
}

################################################################################
# VPC Endpoints
################################################################################

output "vpc_endpoints" {
  description = "Bedrock interface endpoints, keyed by service"
  value       = module.vpc_endpoints.endpoints
}
