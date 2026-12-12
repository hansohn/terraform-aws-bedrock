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

  mock_resource "aws_s3_bucket" {
    defaults = {
      arn = "arn:aws:s3:::bedrock-invocation-logging-123456789012"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/bedrock-invocation-logging"
    }
  }
}

run "default" {
  command = apply

  assert {
    condition     = module.invocation_logging.cloudwatch_log_group_name == "/aws/bedrock/bedrock-invocation-logging"
    error_message = "Logs should go to the example log group."
  }

  assert {
    condition     = module.invocation_logging.iam_role_arn == "arn:aws:iam::123456789012:role/bedrock-invocation-logging"
    error_message = "The module should create the CloudWatch delivery role."
  }

  assert {
    condition     = module.invocation_logging.s3_bucket_policy != null
    error_message = "The module should build the bucket policy it attaches to the log bucket."
  }

  assert {
    condition     = module.invocation_logging_disabled.region == null && module.invocation_logging_disabled.iam_role_arn == null
    error_message = "The disabled module should create nothing."
  }
}
