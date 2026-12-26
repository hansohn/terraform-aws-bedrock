provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

locals {
  name = "bedrock-kb-s3-vectors"

  # Bucket names are global, so include the account ID.
  bucket_name = "${local.name}-${data.aws_caller_identity.current.account_id}"

  tags = {
    Example    = local.name
    GithubRepo = "terraform-aws-bedrock"
  }
}

data "aws_bedrock_foundation_model" "embedding" {
  region   = var.region
  model_id = var.embedding_model_id
}

################################################################################
# Knowledge Base
################################################################################

module "knowledge_base" {
  source = "../../modules/knowledge-base"

  name        = local.name
  description = "Documents in an S3 Vectors index that you own"
  type        = "VECTOR"

  embedding_model_arn           = data.aws_bedrock_foundation_model.embedding.model_arn
  embedding_model_configuration = { dimensions = var.embedding_dimensions }

  storage_configuration = {
    s3_vectors_configuration = { index_arn = module.vectors.index_arns["documents"] }
  }

  data_sources = {
    documents = {
      s3_configuration = { bucket_name = module.documents_bucket.s3_bucket_id }

      vector_ingestion_configuration = {
        chunking_configuration = {
          chunking_strategy                 = "FIXED_SIZE"
          fixed_size_chunking_configuration = { max_tokens = 300, overlap_percentage = 20 }
        }
      }
    }
  }

  tags = local.tags
}

################################################################################
# S3 Vectors
################################################################################

module "vectors" {
  source  = "terraform-aws-modules/s3-bucket/aws//modules/vectors"
  version = "~> 5.18"

  vector_bucket_name = "${local.bucket_name}-index"

  # For the example only: lets `terraform destroy` delete the vectors.
  force_destroy = true

  indexes = {
    documents = {
      index_name      = "documents"
      data_type       = "float32"
      dimension       = var.embedding_dimensions
      distance_metric = "cosine"

      # Bedrock stores the chunk text here. Filterable metadata has a small size limit.
      metadata_configuration = {
        non_filterable_metadata_keys = ["AMAZON_BEDROCK_TEXT", "AMAZON_BEDROCK_METADATA"]
      }
    }
  }

  tags = local.tags
}

################################################################################
# Documents Bucket
################################################################################

# SSE-S3 keeps this example free of a KMS key. examples/knowledge-base-managed shows SSE-KMS.
#trivy:ignore:AVD-AWS-0132
module "documents_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "~> 5.18"

  bucket = local.bucket_name

  # For the example only: lets `terraform destroy` delete the documents.
  force_destroy = true

  attach_deny_insecure_transport_policy = true

  tags = local.tags
}
