################################################################################
# Foundation Model Agreements
################################################################################

data "aws_bedrock_foundation_model_agreement_offers" "this" {
  for_each = { for k, v in var.model_agreements : k => v if var.create }

  region = var.region

  model_id   = each.key
  offer_type = each.value.offer_type
}

resource "aws_bedrock_foundation_model_agreement" "this" {
  for_each = { for k, v in var.model_agreements : k => v if var.create }

  region = var.region

  model_id    = each.key
  offer_token = try(data.aws_bedrock_foundation_model_agreement_offers.this[each.key].offers[0].offer_token, null)

  lifecycle {
    precondition {
      condition     = length(data.aws_bedrock_foundation_model_agreement_offers.this[each.key].offers) > 0
      error_message = "Model ${each.key} has no ${each.value.offer_type} offer. Check the model ID and `offer_type`. Models that need no agreement have no offer."
    }

    # Offer tokens rotate; an accepted agreement stays valid.
    ignore_changes = [offer_token]
  }
}

################################################################################
# Use Case For Model Access
################################################################################

resource "aws_bedrock_use_case_for_model_access" "this" {
  count = var.create && var.create_use_case_for_model_access ? 1 : 0

  form_data = jsonencode({
    companyName         = var.use_case_for_model_access.company_name
    companyWebsite      = var.use_case_for_model_access.company_website
    intendedUsers       = var.use_case_for_model_access.intended_users
    industryOption      = var.use_case_for_model_access.industry_option
    otherIndustryOption = var.use_case_for_model_access.other_industry_option
    useCases            = var.use_case_for_model_access.use_cases
  })
}
