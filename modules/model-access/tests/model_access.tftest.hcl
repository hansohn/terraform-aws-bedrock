mock_provider "aws" {
  mock_data "aws_bedrock_foundation_model_agreement_offers" {
    defaults = {
      offers = [
        {
          offer_id     = "offer-1"
          offer_token  = "token-1"
          term_details = []
        },
      ]
    }
  }
}

run "nothing_is_accepted_by_default" {
  command = plan

  assert {
    condition     = length(aws_bedrock_foundation_model_agreement.this) == 0 && length(aws_bedrock_use_case_for_model_access.this) == 0
    error_message = "No terms should be accepted unless explicitly requested."
  }
}

run "model_agreements" {
  command = apply

  variables {
    model_agreements = {
      "cohere.command-r-plus-v1:0" = {}
    }
  }

  assert {
    condition     = aws_bedrock_foundation_model_agreement.this["cohere.command-r-plus-v1:0"].offer_token == "token-1"
    error_message = "The agreement should accept the current offer."
  }

  assert {
    condition     = data.aws_bedrock_foundation_model_agreement_offers.this["cohere.command-r-plus-v1:0"].offer_type == "PUBLIC"
    error_message = "The offer type should default to PUBLIC."
  }
}

run "disabled" {
  command = plan

  variables {
    create = false
    model_agreements = {
      "cohere.command-r-plus-v1:0" = {}
    }
  }

  assert {
    condition     = length(aws_bedrock_foundation_model_agreement.this) == 0
    error_message = "No resources should be planned when create is false."
  }
}

run "use_case_form" {
  command = plan

  variables {
    create_use_case_for_model_access = true
    use_case_for_model_access = {
      company_name    = "Example Corp"
      company_website = "https://example.com"
      intended_users  = "0"
      industry_option = "Technology"
      use_cases       = "Internal developer tooling"
    }
  }

  assert {
    condition     = jsondecode(aws_bedrock_use_case_for_model_access.this[0].form_data).companyName == "Example Corp"
    error_message = "Form fields should map to the API's camelCase keys."
  }

  assert {
    condition     = jsondecode(aws_bedrock_use_case_for_model_access.this[0].form_data).otherIndustryOption == ""
    error_message = "otherIndustryOption should default to an empty string."
  }
}

run "use_case_form_requires_answers" {
  command = plan

  variables {
    create_use_case_for_model_access = true
  }

  expect_failures = [var.use_case_for_model_access]
}

run "agreement_requires_an_offer" {
  command = plan

  override_data {
    target = data.aws_bedrock_foundation_model_agreement_offers.this["cohere.command-r-plus-v1:0"]
    values = {
      offers = []
    }
  }

  variables {
    model_agreements = {
      "cohere.command-r-plus-v1:0" = {}
    }
  }

  expect_failures = [aws_bedrock_foundation_model_agreement.this]
}
