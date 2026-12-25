provider "aws" {
  region = var.region
}

locals {
  name = "bedrock-invocation-logging"

  tags = {
    Example    = local.name
    GithubRepo = "terraform-aws-bedrock"
  }
}

data "aws_caller_identity" "current" {}

################################################################################
# Invocation Logging
################################################################################

# Invocation logging is one configuration per account and Region, so this example has
# a single enabled instance. It delivers to S3 and to CloudWatch Logs, with large
# CloudWatch payloads in the same bucket.
module "invocation_logging" {
  source = "../../modules/invocation-logging"

  s3_config = {
    bucket_name = module.log_bucket.s3_bucket_id
    key_prefix  = "invocations"
  }
  attach_s3_bucket_policy = true

  cloudwatch_config = {
    large_data_delivery_s3_config = {
      bucket_name = module.log_bucket.s3_bucket_id
      key_prefix  = "large-data"
    }
  }
  cloudwatch_log_group_name              = "/aws/bedrock/${local.name}"
  cloudwatch_log_group_retention_in_days = 30
  cloudwatch_log_group_class             = "INFREQUENT_ACCESS"

  # Log text only.
  image_data_delivery_enabled     = false
  embedding_data_delivery_enabled = false
  video_data_delivery_enabled     = false

  iam_role_name = local.name

  tags = local.tags
}

module "invocation_logging_disabled" {
  source = "../../modules/invocation-logging"

  create = false
}

################################################################################
# Supporting Resources
################################################################################

# SSE-S3 keeps this example free of a KMS key. examples/secure-baseline shows SSE-KMS.
#trivy:ignore:AVD-AWS-0132
module "log_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "~> 5.18"

  bucket        = "${local.name}-${data.aws_caller_identity.current.account_id}"
  force_destroy = true

  # Bedrock requires ACLs disabled.
  control_object_ownership = true
  object_ownership         = "BucketOwnerEnforced"

  tags = local.tags
}
