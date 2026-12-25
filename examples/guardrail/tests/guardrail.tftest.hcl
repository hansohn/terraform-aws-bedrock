# Mocked end-to-end apply of the example. It does not replace a real-account plan.
mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_resource "aws_bedrock_guardrail" {
    defaults = {
      guardrail_arn = "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"
      guardrail_id  = "gr1"
      version       = "DRAFT"
    }
  }

  mock_resource "aws_bedrock_guardrail_version" {
    defaults = {
      version = "1"
    }
  }
}

run "default" {
  command = apply

  assert {
    condition     = module.guardrail.guardrail_identifier == "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1:1"
    error_message = "The guardrail should publish a version."
  }

  assert {
    condition     = module.guardrail.resource_policy == null && module.guardrail_cross_region.enforced_configuration_id == null
    error_message = "Sharing and account-wide enforcement should be off by default."
  }

  assert {
    condition     = module.guardrail_cross_region.guardrail_profile_arn == "arn:aws:bedrock:us-east-1:123456789012:guardrail-profile/us.guardrail.v1:0"
    error_message = "The guardrail profile ID should be expanded to an ARN."
  }

  assert {
    condition     = module.guardrail_draft.version == "DRAFT"
    error_message = "The draft guardrail should not publish a version."
  }

  assert {
    condition     = module.guardrail_disabled.guardrail_arn == null
    error_message = "The disabled module should create nothing."
  }
}

run "shared_and_enforced" {
  command = apply

  variables {
    shared_account_ids             = ["210987654321"]
    enforce_guardrail_account_wide = true
  }

  assert {
    condition     = module.guardrail.resource_policy != null
    error_message = "The guardrail should be shared when accounts are given."
  }

  assert {
    condition     = module.guardrail_cross_region.enforced_configuration_id != null
    error_message = "Account-wide enforcement should be created when requested."
  }
}
