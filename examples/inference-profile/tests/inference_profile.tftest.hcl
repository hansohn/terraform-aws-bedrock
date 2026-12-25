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

  mock_data "aws_bedrock_inference_profile" {
    defaults = {
      inference_profile_arn = "arn:aws:bedrock:us-east-1:123456789012:inference-profile/us.example-v1:0"
    }
  }

  mock_resource "aws_bedrock_inference_profile" {
    defaults = {
      arn = "arn:aws:bedrock:us-east-1:123456789012:application-inference-profile/ip1"
      models = [
        { model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example-v1:0" },
      ]
    }
  }

  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/consumer"
    }
  }
}

variables {
  inference_profile_id = "us.example-v1:0"
}

run "default" {
  command = apply

  assert {
    condition     = module.inference_profile.consumer_policy_arn != null && module.inference_profile_guarded.consumer_policy_arn != null
    error_message = "Both profiles should have a consumer policy."
  }

  assert {
    condition     = module.inference_profile_single_region.arn == null
    error_message = "No single-Region profile should be created without a foundation model ARN."
  }

  assert {
    condition     = module.inference_profile_disabled.arn == null
    error_message = "The disabled module should create nothing."
  }
}

run "single_region" {
  command = apply

  variables {
    foundation_model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example-v1:0"
  }

  assert {
    condition     = module.inference_profile_single_region.arn != null
    error_message = "A single-Region profile should be created from the foundation model ARN."
  }
}
