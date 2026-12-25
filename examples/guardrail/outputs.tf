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

output "resource_policy" {
  description = "Resource policy of the guardrail, when it is shared"
  value       = module.guardrail.resource_policy
}

################################################################################
# Cross-Region Guardrail
################################################################################

output "cross_region_guardrail_identifier" {
  description = "STANDARD tier guardrail ARN qualified with its published version"
  value       = module.guardrail_cross_region.guardrail_identifier
}

output "cross_region_guardrail_profile_arn" {
  description = "ARN of the guardrail profile the STANDARD tier guardrail uses"
  value       = module.guardrail_cross_region.guardrail_profile_arn
}

output "enforced_configuration_id" {
  description = "ID of the account-level enforced guardrail configuration"
  value       = module.guardrail_cross_region.enforced_configuration_id
}

################################################################################
# Draft Guardrail
################################################################################

output "draft_guardrail_id" {
  description = "ID of the DRAFT-only guardrail"
  value       = module.guardrail_draft.guardrail_id
}
