# Mocked end-to-end apply of the composed example. It catches wiring errors that
# per-module tests cannot, such as `count` depending on a value only known after
# another module is applied. It does not replace a real-account plan.
mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition  = "aws"
      dns_suffix = "amazonaws.com"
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

  mock_data "aws_bedrock_inference_profile" {
    defaults = {
      inference_profile_arn = "arn:aws:bedrock:us-east-1:123456789012:inference-profile/us.example-v1:0"
    }
  }

  mock_resource "aws_kms_key" {
    defaults = {
      arn = "arn:aws:kms:us-east-1:123456789012:key/11111111-1111-1111-1111-111111111111"
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = {
      arn = "arn:aws:s3:::bedrock-baseline-invocation-logs-123456789012"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/bedrock-invocation-logging"
    }
  }

  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/bedrock-baseline-default"
    }
  }

  mock_resource "aws_bedrock_guardrail" {
    defaults = {
      guardrail_arn = "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"
      version       = "DRAFT"
    }
  }

  mock_resource "aws_bedrock_guardrail_version" {
    defaults = {
      version = "1"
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
}

variables {
  inference_profile_id           = "us.example-v1:0"
  enforce_guardrail_account_wide = true
  vpc_id                         = "vpc-0123456789abcdef0"
  private_subnet_ids             = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
  vpc_cidr_blocks                = ["10.0.0.0/16"]
}

run "baseline" {
  command = apply

  # A different ARN from the log key, so the test finds a guardrail that uses the log key.
  override_resource {
    target = module.guardrail_kms.aws_kms_key.this[0]
    values = {
      arn = "arn:aws:kms:us-east-1:123456789012:key/22222222-2222-2222-2222-222222222222"
    }
  }

  assert {
    condition     = module.guardrail.guardrail_identifier == "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1:1"
    error_message = "The guardrail should publish a version."
  }

  assert {
    condition     = module.guardrail.enforced_configuration_id != null
    error_message = "Account-wide enforcement should be created when requested."
  }

  assert {
    condition     = length(module.invocation_logging.kms_key_statements) == 2
    error_message = "The KMS key should receive statements for Bedrock (S3) and CloudWatch Logs."
  }

  assert {
    condition     = module.inference_profile.consumer_policy_arn != null
    error_message = "The consumer policy should be created."
  }

  assert {
    condition     = module.guardrail.consumer_policy_guardrail.kms_key_arn == "arn:aws:kms:us-east-1:123456789012:key/22222222-2222-2222-2222-222222222222"
    error_message = "The guardrail should use its own KMS key, not the log key."
  }

  assert {
    condition     = length(module.vpc_endpoints.endpoints) == 4
    error_message = "Interface endpoints should be created for the four Bedrock services."
  }
}

run "without_vpc" {
  command = plan

  variables {
    vpc_id = null
  }

  assert {
    condition     = length(module.vpc_endpoints.endpoints) == 0
    error_message = "No endpoints should be created without a VPC."
  }
}
