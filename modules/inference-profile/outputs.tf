################################################################################
# Inference Profile
################################################################################

output "arn" {
  description = "ARN of the application inference profile. Pass it as the model ID when invoking Bedrock"
  value       = try(aws_bedrock_inference_profile.this[0].arn, null)
}

output "id" {
  description = "ID of the application inference profile"
  value       = try(aws_bedrock_inference_profile.this[0].id, null)
}

output "name" {
  description = "Name of the application inference profile"
  value       = try(aws_bedrock_inference_profile.this[0].name, null)
}

output "status" {
  description = "Status of the application inference profile"
  value       = try(aws_bedrock_inference_profile.this[0].status, null)
}

output "type" {
  description = "Type of the inference profile (`APPLICATION`)"
  value       = try(aws_bedrock_inference_profile.this[0].type, null)
}

output "model_arns" {
  description = "Foundation model ARNs the profile routes to, one per Region"
  value       = try(aws_bedrock_inference_profile.this[0].models[*].model_arn, [])
}

################################################################################
# Consumer Policy
################################################################################

output "consumer_policy_json" {
  description = "IAM policy document that lets callers invoke models only through this inference profile, and only with `consumer_policy_guardrail` when set"
  value       = try(data.aws_iam_policy_document.consumer[0].json, null)
}

output "consumer_policy_arn" {
  description = "ARN of the consumer IAM policy"
  value       = try(aws_iam_policy.consumer[0].arn, null)
}

output "consumer_policy_name" {
  description = "Name of the consumer IAM policy"
  value       = try(aws_iam_policy.consumer[0].name, null)
}
