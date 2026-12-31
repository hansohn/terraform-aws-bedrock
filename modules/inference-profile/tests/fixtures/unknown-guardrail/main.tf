# This block is not in versions.tf, because CI treats each directory with that file as a module.
terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}

# The output of this resource is unknown until it is applied.
resource "terraform_data" "arn" {
  input = "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"
}

module "inference_profile" {
  source = "../../.."

  name      = "team-a"
  copy_from = "arn:aws:bedrock:us-east-1::foundation-model/anthropic.example-v1:0"

  create_consumer_policy = true
  consumer_policy_guardrail = {
    arn         = terraform_data.arn.output
    version     = terraform_data.arn.output
    profile_arn = null
    kms_key_arn = terraform_data.arn.output
  }
}

output "consumer_policy_arn" {
  value = module.inference_profile.consumer_policy_arn
}
