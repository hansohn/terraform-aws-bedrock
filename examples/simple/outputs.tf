################################################################################
# Guardrail
################################################################################

output "guardrail_id" {
  description = "ID of the guardrail. Pass it with version `DRAFT` when invoking a model"
  value       = module.guardrail.guardrail_id
}

output "guardrail_identifier" {
  description = "Guardrail identifier for the `bedrock:GuardrailIdentifier` IAM condition key"
  value       = module.guardrail.guardrail_identifier
}

################################################################################
# Invocation Logging
################################################################################

output "invocation_log_group_name" {
  description = "CloudWatch log group receiving model invocation logs"
  value       = module.invocation_logging.cloudwatch_log_group_name
}

################################################################################
# Inference Profile
################################################################################

output "inference_profile_arn" {
  description = "ARN of the application inference profile. Use it as the model ID"
  value       = module.inference_profile.arn
}

output "consumer_policy_json" {
  description = "IAM policy that lets a caller invoke models through the inference profile"
  value       = module.inference_profile.consumer_policy_json
}
