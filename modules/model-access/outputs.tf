################################################################################
# Foundation Model Agreements
################################################################################

output "model_agreements" {
  description = "Accepted model agreements, keyed by model ID"
  value       = aws_bedrock_foundation_model_agreement.this
}

output "model_agreement_offers" {
  description = "Terms of the offer accepted for each model (legal, pricing, support and validity), keyed by model ID"
  value       = { for k, v in data.aws_bedrock_foundation_model_agreement_offers.this : k => try(v.offers[0].term_details, null) }
}

################################################################################
# Use Case For Model Access
################################################################################

output "use_case_for_model_access_submitted" {
  description = "Whether the Anthropic first-time-use form is managed by this module"
  value       = length(aws_bedrock_use_case_for_model_access.this) > 0
}
