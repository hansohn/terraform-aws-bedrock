provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

locals {
  name = "bedrock-kb-managed"

  # Bucket names are global, so include the account ID.
  bucket_name = "${local.name}-${data.aws_caller_identity.current.account_id}"

  tags = {
    Example    = local.name
    GithubRepo = "terraform-aws-bedrock"
  }
}

################################################################################
# Knowledge Base
################################################################################

# Bedrock runs the vector store and the embedding model.
module "knowledge_base" {
  source = "../../modules/knowledge-base"

  name        = local.name
  description = "Documents in a vector store that Bedrock manages"
  kms_key_arn = module.kms.key_arn

  # Lets the role read the encrypted documents.
  iam_role_source_kms_key_arns = [module.kms.key_arn]

  data_sources = {
    documents = {
      s3_configuration = { bucket_name = module.documents_bucket.s3_bucket_id }
      sync_schedule    = { weekly = { day_of_week = "SUNDAY" } }

      vector_ingestion_configuration = {
        parsing_configuration = { parsing_strategy = "SMART_PARSING" }
      }
    }
  }

  tags = local.tags
}

################################################################################
# KMS Key
################################################################################

module "kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "~> 4.2"

  aliases                 = [local.name]
  description             = "Encrypts the managed knowledge base and its documents"
  deletion_window_in_days = 7
  key_statements          = module.knowledge_base.kms_key_statements

  tags = local.tags
}

################################################################################
# Documents Bucket
################################################################################

module "documents_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "~> 5.18"

  bucket = local.bucket_name

  # For the example only: lets `terraform destroy` delete the documents.
  force_destroy = true

  attach_deny_insecure_transport_policy = true

  server_side_encryption_configuration = {
    rule = {
      apply_server_side_encryption_by_default = {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = module.kms.key_arn
      }
      bucket_key_enabled = true
    }
  }

  tags = local.tags
}
