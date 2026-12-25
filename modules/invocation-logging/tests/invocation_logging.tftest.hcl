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

  # The mocked provider cannot render policy JSON; give documents a valid body so
  # resources that consume them can be applied.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/bedrock-invocation-logging-1"
    }
  }
}

variables {
  tags = {
    Environment = "test"
  }
}

run "disabled" {
  command = plan

  variables {
    create = false
  }

  assert {
    condition     = length(aws_bedrock_model_invocation_logging_configuration.this) == 0 && length(aws_iam_role.this) == 0
    error_message = "No resources should be planned when create is false."
  }
}

run "requires_a_destination" {
  command = plan

  expect_failures = [var.s3_config]
}

run "cloudwatch_creates_log_group_and_role" {
  command = apply

  variables {
    cloudwatch_config = {}
    cloudwatch_log_group_tags = {
      Retention = "90d"
    }
  }

  assert {
    condition     = aws_cloudwatch_log_group.this[0].name == "/aws/bedrock/model-invocations" && aws_cloudwatch_log_group.this[0].retention_in_days == 90
    error_message = "The log group should be created with the default name and retention."
  }

  assert {
    condition     = aws_cloudwatch_log_group.this[0].tags == tomap({ Environment = "test", Retention = "90d" })
    error_message = "Log group tags should merge module and log group tags."
  }

  assert {
    condition     = aws_iam_role.this[0].name_prefix == "bedrock-invocation-logging-" && aws_iam_role.this[0].tags == tomap({ Environment = "test" })
    error_message = "The delivery role should use a name prefix and carry module tags."
  }

  assert {
    condition     = aws_bedrock_model_invocation_logging_configuration.this[0].logging_config[0].cloudwatch_config[0].role_arn == "arn:aws:iam::123456789012:role/bedrock-invocation-logging-1"
    error_message = "The logging configuration should use the created role."
  }

  assert {
    condition     = data.aws_iam_policy_document.cloudwatch[0].statement[0].resources == toset(["arn:aws:logs:us-east-1:123456789012:log-group:/aws/bedrock/model-invocations:log-stream:aws/bedrock/modelinvocations"])
    error_message = "The role should only write to the Bedrock log stream in the log group."
  }

  assert {
    condition     = length(data.aws_iam_policy_document.assume_role[0].statement[0].condition) == 2
    error_message = "The trust policy should be scoped with aws:SourceAccount and aws:SourceArn."
  }

  assert {
    condition     = length(data.aws_iam_policy_document.s3) == 0 && length(aws_s3_bucket_policy.this) == 0
    error_message = "No S3 policy should be generated without s3_config."
  }

  assert {
    condition     = jsonencode(output.kms_key_statements[0].principals[0].identifiers) == jsonencode(["logs.us-east-1.amazonaws.com"])
    error_message = "KMS statements should grant the Regional CloudWatch Logs principal."
  }

  assert {
    condition     = jsonencode(output.kms_key_statements[0].condition[0].values) == jsonencode(["arn:aws:logs:us-east-1:123456789012:log-group:/aws/bedrock/model-invocations"])
    error_message = "The CloudWatch Logs KMS statement should be scoped to the log group."
  }
}

run "cloudwatch_bring_your_own" {
  command = plan

  variables {
    create_cloudwatch_log_group = false
    create_iam_role             = false
    cloudwatch_config = {
      log_group_name = "existing"
      role_arn       = "arn:aws:iam::123456789012:role/existing"
    }
  }

  assert {
    condition     = length(aws_cloudwatch_log_group.this) == 0 && length(aws_iam_role.this) == 0
    error_message = "No log group or role should be created when bringing your own."
  }

  assert {
    condition     = aws_bedrock_model_invocation_logging_configuration.this[0].logging_config[0].cloudwatch_config[0].log_group_name == "existing"
    error_message = "The existing log group should be used."
  }

  assert {
    condition     = output.iam_role_arn == "arn:aws:iam::123456789012:role/existing"
    error_message = "iam_role_arn should report the role passed in."
  }
}

run "cloudwatch_bring_your_own_requires_role" {
  command = plan

  variables {
    create_iam_role   = false
    cloudwatch_config = {}
  }

  expect_failures = [var.cloudwatch_config]
}

run "s3_policy_with_prefix" {
  command = plan

  variables {
    s3_config = {
      bucket_name = "logs"
      key_prefix  = "bedrock/"
    }
  }

  assert {
    condition     = data.aws_iam_policy_document.s3[0].statement[0].resources == toset(["arn:aws:s3:::logs/bedrock/AWSLogs/123456789012/BedrockModelInvocationLogs/*"])
    error_message = "The bucket policy should only allow writes to the Bedrock log path."
  }

  assert {
    condition     = length(aws_s3_bucket_policy.this) == 0
    error_message = "The bucket policy should not be attached unless requested."
  }

  assert {
    condition     = aws_bedrock_model_invocation_logging_configuration.this[0].logging_config[0].s3_config[0].key_prefix == "bedrock"
    error_message = "Bedrock should receive the same trimmed prefix that the bucket policy uses."
  }

  assert {
    condition = jsonencode([
      for c in data.aws_iam_policy_document.s3[0].statement[0].condition : [c.test, c.variable, c.values]
      ]) == jsonencode([
      ["ArnLike", "aws:SourceArn", ["arn:aws:bedrock:us-east-1:123456789012:*"]],
      ["StringEquals", "aws:SourceAccount", ["123456789012"]],
    ])
    error_message = "Only Bedrock in this account and Region should be able to write logs."
  }

  assert {
    condition     = length(aws_iam_role.this) == 0 && length(aws_cloudwatch_log_group.this) == 0
    error_message = "S3-only delivery needs no role or log group."
  }

  assert {
    condition     = jsonencode(output.kms_key_statements[0].principals[0].identifiers) == jsonencode(["bedrock.amazonaws.com"]) && jsonencode(output.kms_key_statements[0].actions) == jsonencode(["kms:GenerateDataKey"])
    error_message = "The S3 KMS statement should only let Bedrock generate data keys."
  }
}

run "s3_policy_without_prefix" {
  command = plan

  variables {
    s3_config = {
      bucket_name = "logs"
    }
  }

  assert {
    condition     = data.aws_iam_policy_document.s3[0].statement[0].resources == toset(["arn:aws:s3:::logs/AWSLogs/123456789012/BedrockModelInvocationLogs/*"])
    error_message = "Without a prefix, logs are written under AWSLogs/ at the bucket root."
  }
}

run "s3_policy_attached" {
  command = apply

  variables {
    attach_s3_bucket_policy = true
    s3_config = {
      bucket_name = "logs"
    }
  }

  assert {
    condition     = aws_s3_bucket_policy.this[0].bucket == "logs"
    error_message = "The bucket policy should be attached to the destination bucket."
  }
}

run "large_data_shares_bucket" {
  command = plan

  variables {
    s3_config = {
      bucket_name = "logs"
    }
    cloudwatch_config = {
      large_data_delivery_s3_config = {
        bucket_name = "logs"
        key_prefix  = "large"
      }
    }
  }

  assert {
    condition     = length(data.aws_iam_policy_document.s3[0].statement) == 2
    error_message = "A shared bucket's policy should cover both the log path and the large data path."
  }

  assert {
    condition     = data.aws_iam_policy_document.s3[0].statement[1].resources == toset(["arn:aws:s3:::logs/large/*"])
    error_message = "Large data writes should be limited to the large data prefix."
  }
}

run "large_data_only_policy_attached" {
  command = plan

  variables {
    attach_s3_bucket_policy = true
    cloudwatch_config = {
      large_data_delivery_s3_config = {
        bucket_name = "large"
      }
    }
  }

  assert {
    condition     = length(aws_s3_bucket_policy.large_data) == 1 && aws_s3_bucket_policy.large_data[0].bucket == "large"
    error_message = "With no s3_config, the large data policy should be attached to the large data bucket."
  }

  assert {
    condition     = data.aws_iam_policy_document.large_data[0].statement[0].resources == toset(["arn:aws:s3:::large/*"])
    error_message = "Without a prefix, large data writes cover the whole bucket."
  }
}

run "large_data_separate_bucket" {
  command = plan

  variables {
    attach_s3_bucket_policy = true
    s3_config = {
      bucket_name = "logs"
    }
    cloudwatch_config = {
      large_data_delivery_s3_config = {
        bucket_name = "large"
        key_prefix  = "/payloads/"
      }
    }
  }

  assert {
    condition     = length(aws_s3_bucket_policy.this) == 1 && length(aws_s3_bucket_policy.large_data) == 0
    error_message = "Only the primary bucket policy is attached when a separate large data bucket is used."
  }

  assert {
    condition     = length(data.aws_iam_policy_document.s3[0].statement) == 1 && output.large_data_s3_bucket_policy != null
    error_message = "A separate large data bucket gets its own policy output."
  }

  assert {
    condition     = aws_bedrock_model_invocation_logging_configuration.this[0].logging_config[0].cloudwatch_config[0].large_data_delivery_s3_config[0].key_prefix == "payloads"
    error_message = "The large data prefix should be trimmed to match the bucket policy."
  }
}

run "disabled_outputs" {
  command = plan

  variables {
    create = false
    cloudwatch_config = {
      role_arn = "arn:aws:iam::123456789012:role/byo"
    }
  }

  assert {
    condition     = output.iam_role_arn == null && output.cloudwatch_log_group_name == null
    error_message = "A disabled module should not report a role or log group."
  }
}
