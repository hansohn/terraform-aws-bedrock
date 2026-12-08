data "aws_partition" "current" {
  count = var.create ? 1 : 0
}

data "aws_caller_identity" "current" {
  count = var.create ? 1 : 0
}

data "aws_region" "current" {
  count = var.create ? 1 : 0

  region = var.region
}

locals {
  partition  = try(data.aws_partition.current[0].partition, "")
  account_id = try(data.aws_caller_identity.current[0].account_id, "")
  region     = try(data.aws_region.current[0].region, "")

  enable_s3         = var.create && var.s3_config != null
  enable_cloudwatch = var.create && var.cloudwatch_config != null
  # Null checks rather than try(): try() returns an unknown value while any attribute
  # (such as a bucket name from another module) is unknown, which breaks `count`.
  large_data_config = local.enable_cloudwatch ? var.cloudwatch_config.large_data_delivery_s3_config : null

  create_cloudwatch_log_group = local.enable_cloudwatch && var.create_cloudwatch_log_group
  create_iam_role             = local.enable_cloudwatch && var.create_iam_role

  # Taken from inputs rather than the log group resource so that KMS key policies built
  # from the `kms_key_statements` output do not depend on the log group.
  log_group_name = local.create_cloudwatch_log_group ? var.cloudwatch_log_group_name : try(var.cloudwatch_config.log_group_name, null)

  # Bedrock writes S3 logs under `<prefix>/AWSLogs/<account>/BedrockModelInvocationLogs/`.
  s3_key_prefix = try(trim(var.s3_config.key_prefix, "/"), "")
  s3_object_arn = local.enable_s3 ? format(
    "arn:%s:s3:::%s/%sAWSLogs/%s/BedrockModelInvocationLogs/*",
    local.partition, var.s3_config.bucket_name, local.s3_key_prefix != "" ? "${local.s3_key_prefix}/" : "", local.account_id,
  ) : null

  large_data_key_prefix = try(trim(local.large_data_config.key_prefix, "/"), "")
  large_data_object_arn = local.large_data_config != null ? format(
    "arn:%s:s3:::%s/%s*",
    local.partition, local.large_data_config.bucket_name, local.large_data_key_prefix != "" ? "${local.large_data_key_prefix}/" : "",
  ) : null

  # Large data shares the primary bucket policy when both use the same bucket.
  large_data_shares_bucket = local.enable_s3 && local.large_data_config != null ? var.s3_config.bucket_name == local.large_data_config.bucket_name : false

  # Bucket names can be unknown at plan time, so the module only attaches the large data
  # policy when it is the only S3 destination. A separate large data bucket next to
  # `s3_config` needs the `large_data_s3_bucket_policy` output attached in advance.
  attach_large_data_policy = var.attach_s3_bucket_policy && local.large_data_config != null && !local.enable_s3

  bedrock_source_conditions = [
    {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    },
    {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${local.partition}:bedrock:${local.region}:${local.account_id}:*"]
    },
  ]
}

################################################################################
# Logging Configuration
################################################################################

resource "aws_bedrock_model_invocation_logging_configuration" "this" {
  count = var.create ? 1 : 0

  region = var.region

  logging_config {
    text_data_delivery_enabled      = var.text_data_delivery_enabled
    image_data_delivery_enabled     = var.image_data_delivery_enabled
    embedding_data_delivery_enabled = var.embedding_data_delivery_enabled
    video_data_delivery_enabled     = var.video_data_delivery_enabled

    dynamic "s3_config" {
      for_each = local.enable_s3 ? [var.s3_config] : []

      content {
        bucket_name = s3_config.value.bucket_name
        # The same trimmed prefix as the bucket policy, so both always match.
        key_prefix = local.s3_key_prefix != "" ? local.s3_key_prefix : null
      }
    }

    dynamic "cloudwatch_config" {
      for_each = local.enable_cloudwatch ? [var.cloudwatch_config] : []

      content {
        log_group_name = local.create_cloudwatch_log_group ? aws_cloudwatch_log_group.this[0].name : cloudwatch_config.value.log_group_name
        role_arn       = local.create_iam_role ? aws_iam_role.this[0].arn : cloudwatch_config.value.role_arn

        dynamic "large_data_delivery_s3_config" {
          for_each = local.large_data_config != null ? [local.large_data_config] : []

          content {
            bucket_name = large_data_delivery_s3_config.value.bucket_name
            key_prefix  = local.large_data_key_prefix != "" ? local.large_data_key_prefix : null
          }
        }
      }
    }
  }

  # Bedrock checks write access when the configuration is saved, so grant it first.
  depends_on = [
    aws_s3_bucket_policy.this,
    aws_s3_bucket_policy.large_data,
    aws_iam_role_policy.this,
  ]
}

################################################################################
# S3 Bucket Policy
################################################################################

data "aws_iam_policy_document" "s3" {
  count = local.enable_s3 ? 1 : 0

  source_policy_documents   = var.source_s3_bucket_policy_documents
  override_policy_documents = var.override_s3_bucket_policy_documents

  statement {
    sid       = "AmazonBedrockLogsWrite"
    actions   = ["s3:PutObject"]
    resources = [local.s3_object_arn]

    principals {
      type        = "Service"
      identifiers = ["bedrock.amazonaws.com"]
    }

    dynamic "condition" {
      for_each = local.bedrock_source_conditions

      content {
        test     = condition.value.test
        variable = condition.value.variable
        values   = condition.value.values
      }
    }
  }

  dynamic "statement" {
    for_each = local.large_data_shares_bucket ? [local.large_data_object_arn] : []

    content {
      sid       = "AmazonBedrockLargeDataWrite"
      actions   = ["s3:PutObject"]
      resources = [statement.value]

      principals {
        type        = "Service"
        identifiers = ["bedrock.amazonaws.com"]
      }

      dynamic "condition" {
        for_each = local.bedrock_source_conditions

        content {
          test     = condition.value.test
          variable = condition.value.variable
          values   = condition.value.values
        }
      }
    }
  }
}

data "aws_iam_policy_document" "large_data" {
  count = local.large_data_config != null ? 1 : 0

  source_policy_documents   = var.source_s3_bucket_policy_documents
  override_policy_documents = var.override_s3_bucket_policy_documents

  statement {
    sid       = "AmazonBedrockLargeDataWrite"
    actions   = ["s3:PutObject"]
    resources = [local.large_data_object_arn]

    principals {
      type        = "Service"
      identifiers = ["bedrock.amazonaws.com"]
    }

    dynamic "condition" {
      for_each = local.bedrock_source_conditions

      content {
        test     = condition.value.test
        variable = condition.value.variable
        values   = condition.value.values
      }
    }
  }
}

resource "aws_s3_bucket_policy" "this" {
  count = local.enable_s3 && var.attach_s3_bucket_policy ? 1 : 0

  region = var.region

  bucket = var.s3_config.bucket_name
  policy = data.aws_iam_policy_document.s3[0].json
}

resource "aws_s3_bucket_policy" "large_data" {
  count = local.attach_large_data_policy ? 1 : 0

  region = var.region

  bucket = local.large_data_config.bucket_name
  policy = data.aws_iam_policy_document.large_data[0].json
}

################################################################################
# CloudWatch Log Group
################################################################################

resource "aws_cloudwatch_log_group" "this" {
  count = local.create_cloudwatch_log_group ? 1 : 0

  region = var.region

  name              = var.cloudwatch_log_group_name
  retention_in_days = var.cloudwatch_log_group_retention_in_days
  kms_key_id        = var.cloudwatch_log_group_kms_key_id
  log_group_class   = var.cloudwatch_log_group_class

  tags = merge(var.tags, var.cloudwatch_log_group_tags)
}

################################################################################
# IAM Role
################################################################################

data "aws_iam_policy_document" "assume_role" {
  count = local.create_iam_role ? 1 : 0

  statement {
    sid     = "BedrockAssumeRole"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["bedrock.amazonaws.com"]
    }

    dynamic "condition" {
      for_each = local.bedrock_source_conditions

      content {
        test     = condition.value.test
        variable = condition.value.variable
        values   = condition.value.values
      }
    }
  }
}

resource "aws_iam_role" "this" {
  count = local.create_iam_role ? 1 : 0

  name        = var.iam_role_use_name_prefix ? null : var.iam_role_name
  name_prefix = var.iam_role_use_name_prefix ? "${var.iam_role_name}-" : null
  path        = var.iam_role_path
  description = var.iam_role_description

  assume_role_policy    = data.aws_iam_policy_document.assume_role[0].json
  permissions_boundary  = var.iam_role_permissions_boundary
  force_detach_policies = true

  tags = merge(var.tags, var.iam_role_tags)
}

data "aws_iam_policy_document" "cloudwatch" {
  count = local.create_iam_role ? 1 : 0

  statement {
    sid       = "DeliverInvocationLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:${local.partition}:logs:${local.region}:${local.account_id}:log-group:${local.log_group_name}:log-stream:aws/bedrock/modelinvocations"]
  }
}

resource "aws_iam_role_policy" "this" {
  count = local.create_iam_role ? 1 : 0

  name   = "cloudwatch-logs"
  role   = aws_iam_role.this[0].id
  policy = data.aws_iam_policy_document.cloudwatch[0].json
}
