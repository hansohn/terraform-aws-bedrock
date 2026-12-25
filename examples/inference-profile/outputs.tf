################################################################################
# Inference Profile
################################################################################

output "arn" {
  description = "ARN of the cross-Region application inference profile. Use it as the model ID"
  value       = module.inference_profile.arn
}

output "model_arns" {
  description = "Foundation model ARNs the cross-Region profile routes to"
  value       = module.inference_profile.model_arns
}

output "consumer_policy_arn" {
  description = "ARN of the consumer IAM policy for the cross-Region profile"
  value       = module.inference_profile.consumer_policy_arn
}

################################################################################
# Guarded Inference Profile
################################################################################

output "guarded_arn" {
  description = "ARN of the application inference profile that requires the guardrail"
  value       = module.inference_profile_guarded.arn
}

output "guarded_consumer_policy_json" {
  description = "Consumer policy that only allows invocations that apply the guardrail"
  value       = module.inference_profile_guarded.consumer_policy_json
}

################################################################################
# Single-Region Inference Profile
################################################################################

output "single_region_arn" {
  description = "ARN of the single-Region application inference profile"
  value       = module.inference_profile_single_region.arn
}
