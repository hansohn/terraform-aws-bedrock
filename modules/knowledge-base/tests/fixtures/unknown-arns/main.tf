# This block is not in versions.tf, because CI treats each directory with that file as a module.
terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.69"
    }
  }
}

# The output of this resource is unknown until it is applied.
resource "terraform_data" "arn" {
  input = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
}

module "vector" {
  source = "../../.."

  name                = "vector"
  type                = "VECTOR"
  embedding_model_arn = terraform_data.arn.output

  storage_configuration = { s3_vectors_configuration = { index_arn = terraform_data.arn.output } }
  data_sources          = { docs = { s3_configuration = { bucket_name = terraform_data.arn.output } } }
}

module "managed" {
  source = "../../.."

  name                = "managed"
  embedding_model_arn = terraform_data.arn.output
  kms_key_arn         = terraform_data.arn.output

  data_sources = { docs = { s3_configuration = { bucket_name = terraform_data.arn.output } } }
}
