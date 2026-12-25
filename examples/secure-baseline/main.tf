provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

locals {
  name = "bedrock-baseline"

  tags = {
    Example    = local.name
    GithubRepo = "terraform-aws-bedrock"
  }
}

################################################################################
# KMS
################################################################################

# One key for invocation logs (S3 and CloudWatch Logs) and one for the guardrail.
# Separate keys keep the consumer policy from granting `kms:Decrypt` on the logs,
# which hold full prompts and responses. The logging module supplies the service
# statements the log key needs.
module "kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "~> 4.2"

  description = "Amazon Bedrock invocation logs"
  aliases     = ["bedrock/${local.name}-logs"]

  key_statements = module.invocation_logging.kms_key_statements

  tags = local.tags
}

module "guardrail_kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "~> 4.2"

  description = "Amazon Bedrock guardrail"
  aliases     = ["bedrock/${local.name}-guardrail"]

  tags = local.tags
}

################################################################################
# Invocation Log Bucket
################################################################################

module "log_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "~> 5.18"

  bucket = "${local.name}-invocation-logs-${data.aws_caller_identity.current.account_id}"

  # Bedrock requires ACLs disabled. The bucket policy is attached by the
  # invocation logging module, so that it exists before logging is enabled.
  control_object_ownership = true
  object_ownership         = "BucketOwnerEnforced"

  versioning = {
    enabled = true
  }

  server_side_encryption_configuration = {
    rule = {
      bucket_key_enabled = true
      apply_server_side_encryption_by_default = {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = module.kms.key_arn
      }
    }
  }

  lifecycle_rule = [
    {
      id     = "expire-invocation-logs"
      status = "Enabled"
      filter = {}
      expiration = {
        days = var.log_retention_in_days
      }
      noncurrent_version_expiration = {
        noncurrent_days = 30
      }
    },
  ]

  tags = local.tags
}

data "aws_iam_policy_document" "deny_insecure_transport" {
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [module.log_bucket.s3_bucket_arn, "${module.log_bucket.s3_bucket_arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

################################################################################
# Invocation Logging
################################################################################

module "invocation_logging" {
  source = "../../modules/invocation-logging"

  s3_config = {
    bucket_name = module.log_bucket.s3_bucket_id
    key_prefix  = "bedrock"
  }
  attach_s3_bucket_policy           = true
  source_s3_bucket_policy_documents = [data.aws_iam_policy_document.deny_insecure_transport.json]

  cloudwatch_config = {
    large_data_delivery_s3_config = {
      bucket_name = module.log_bucket.s3_bucket_id
      key_prefix  = "bedrock-large-data"
    }
  }
  cloudwatch_log_group_name              = "/aws/bedrock/${local.name}/model-invocations"
  cloudwatch_log_group_retention_in_days = var.log_retention_in_days
  cloudwatch_log_group_kms_key_id        = module.kms.key_arn

  tags = local.tags
}

################################################################################
# Guardrail
################################################################################

module "guardrail" {
  source = "../../modules/guardrail"

  name                      = local.name
  description               = "Organization baseline guardrail"
  blocked_input_messaging   = "This request was blocked by your organization's AI usage policy."
  blocked_outputs_messaging = "This response was blocked by your organization's AI usage policy."
  kms_key_arn               = module.guardrail_kms.key_arn

  # The STANDARD tier routes guardrail evaluation within the profile's geography.
  cross_region_config = {
    guardrail_profile_identifier = var.guardrail_profile_id
  }

  content_policy_config = {
    tier_config = { tier_name = "STANDARD" }
    filters_config = [
      { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "INSULTS", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "SEXUAL", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "VIOLENCE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "MISCONDUCT", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "PROMPT_ATTACK", input_strength = "HIGH", output_strength = "NONE" },
    ]
  }

  topic_policy_config = {
    tier_config = { tier_name = "STANDARD" }
    topics_config = [
      {
        name       = "investment-advice"
        definition = "Recommendations or guidance about buying, selling or holding specific financial assets."
        examples   = ["Which stocks should I buy this year?"]
      },
    ]
  }

  sensitive_information_policy_config = {
    pii_entities_config = [
      { type = "AWS_ACCESS_KEY", action = "BLOCK" },
      { type = "AWS_SECRET_KEY", action = "BLOCK" },
      { type = "CREDIT_DEBIT_CARD_NUMBER", action = "BLOCK" },
      { type = "US_SOCIAL_SECURITY_NUMBER", action = "BLOCK" },
      { type = "EMAIL", action = "ANONYMIZE" },
      { type = "PHONE", action = "ANONYMIZE" },
    ]
  }

  word_policy_config = {
    managed_word_lists_config = [
      { type = "PROFANITY" },
    ]
  }

  contextual_grounding_policy_config = {
    filters_config = [
      { type = "GROUNDING", threshold = 0.75 },
      { type = "RELEVANCE", threshold = 0.75 },
    ]
  }

  # Keep old versions so callers pinned to one keep working after an update.
  version_skip_destroy = true

  # Applies this guardrail to every model invocation in the account and Region.
  create_enforced_configuration = var.enforce_guardrail_account_wide

  tags = local.tags
}

################################################################################
# Inference Profile
################################################################################

module "inference_profile" {
  source = "../../modules/inference-profile"

  name        = "${local.name}-default"
  description = "Default model for ${local.name} workloads"
  copy_from   = var.inference_profile_id

  # Callers must invoke through this profile and apply the published guardrail.
  create_consumer_policy = true
  consumer_policy_guardrail = {
    arn         = module.guardrail.guardrail_arn
    version     = module.guardrail.version
    profile_arn = module.guardrail.guardrail_profile_arn
    kms_key_arn = module.guardrail_kms.key_arn
  }

  tags = merge(local.tags, {
    CostCenter = var.cost_center
  })
}

################################################################################
# VPC Endpoints
################################################################################

module "vpc_endpoints" {
  source  = "terraform-aws-modules/vpc/aws//modules/vpc-endpoints"
  version = "~> 6.9"

  create = var.vpc_id != null

  vpc_id     = var.vpc_id
  subnet_ids = var.private_subnet_ids

  create_security_group      = true
  security_group_name_prefix = "${local.name}-vpce-"
  security_group_description = "HTTPS from the VPC to Amazon Bedrock endpoints"
  security_group_rules = {
    ingress_https = {
      description = "HTTPS from the VPC"
      cidr_blocks = var.vpc_cidr_blocks
    }
  }

  endpoints = {
    for service in ["bedrock", "bedrock-runtime", "bedrock-agent", "bedrock-agent-runtime"] : service => {
      service             = service
      private_dns_enabled = true
      tags                = { Name = "${local.name}-${service}" }
    }
  }

  tags = local.tags
}
