################################################################################
# Guardrail
################################################################################

output "guardrail_arn" {
  description = "ARN of the guardrail"
  value       = try(aws_bedrock_guardrail.this[0].guardrail_arn, null)
}

output "guardrail_id" {
  description = "ID of the guardrail"
  value       = try(aws_bedrock_guardrail.this[0].guardrail_id, null)
}

output "guardrail_status" {
  description = "Status of the guardrail"
  value       = try(aws_bedrock_guardrail.this[0].status, null)
}

output "guardrail_profile_arn" {
  description = "ARN of the guardrail profile used for cross-Region inference, if configured"
  value       = var.create ? local.guardrail_profile_arn : null
}

################################################################################
# Guardrail Version
################################################################################

output "version" {
  description = "Published version number of the guardrail, or `DRAFT` when no version is published"
  value       = try(aws_bedrock_guardrail_version.this[0].version, aws_bedrock_guardrail.this[0].version, null)
}

output "guardrail_identifier" {
  description = "Guardrail ARN qualified with its published version (`<arn>:<version>`), or the unqualified ARN for `DRAFT`. This is the value the `bedrock:GuardrailIdentifier` IAM condition key matches"
  value = try(
    "${aws_bedrock_guardrail.this[0].guardrail_arn}:${aws_bedrock_guardrail_version.this[0].version}",
    aws_bedrock_guardrail.this[0].guardrail_arn,
    null,
  )
}

output "consumer_policy_guardrail" {
  description = "Guardrail in the shape the `inference-profile` module's `consumer_policy_guardrail` input takes. Every attribute is null when `create` is `false`"
  value = {
    arn         = try(aws_bedrock_guardrail.this[0].guardrail_arn, null)
    version     = try(aws_bedrock_guardrail_version.this[0].version, aws_bedrock_guardrail.this[0].version, null)
    profile_arn = var.create ? local.guardrail_profile_arn : null
    kms_key_arn = var.create ? var.kms_key_arn : null
  }
}

################################################################################
# Resource Policy
################################################################################

output "resource_policy" {
  description = "Resource-based policy attached to the guardrail"
  value       = try(aws_bedrock_guardrail_resource_policy.this[0].policy, null)
}

################################################################################
# Enforced Guardrail Configuration
################################################################################

output "enforced_configuration_id" {
  description = "ID of the account-level enforced guardrail configuration"
  value       = try(aws_bedrock_enforced_guardrail_configuration.this[0].config_id, null)
}
