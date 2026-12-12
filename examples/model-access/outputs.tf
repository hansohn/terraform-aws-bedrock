################################################################################
# Model Access
################################################################################

output "model_agreements" {
  description = "Accepted model agreements, keyed by model ID"
  value       = module.model_access.model_agreements
}

output "model_agreement_offers" {
  description = "Terms of the offer accepted for each model. Review them in a plan before applying"
  value       = module.model_access.model_agreement_offers
}

output "use_case_for_model_access_submitted" {
  description = "Whether the Anthropic first-time-use form is managed by this configuration"
  value       = module.model_access.use_case_for_model_access_submitted
}
