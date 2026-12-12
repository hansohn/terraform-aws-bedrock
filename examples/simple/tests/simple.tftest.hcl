# Mocked end-to-end apply of the composed example. It does not replace a
# real-account plan.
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

  mock_data "aws_bedrock_inference_profile" {
    defaults = {
      inference_profile_arn = "arn:aws:bedrock:us-east-1:123456789012:inference-profile/us.example-v1:0"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/bedrock-invocation-logging"
    }
  }

  mock_resource "aws_bedrock_guardrail" {
    defaults = {
      guardrail_arn = "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"
      version       = "DRAFT"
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
  inference_profile_id = "us.example-v1:0"
}

run "simple" {
  command = apply

  assert {
    condition     = module.guardrail.version == "DRAFT"
    error_message = "The guardrail should stay on DRAFT."
  }

  assert {
    condition     = module.invocation_logging.cloudwatch_log_group_name == "/aws/bedrock/bedrock-simple/model-invocations"
    error_message = "Invocation logs should go to the example log group."
  }

  assert {
    condition     = module.inference_profile.consumer_policy_arn == null
    error_message = "The simple example should not create IAM policies."
  }
}
