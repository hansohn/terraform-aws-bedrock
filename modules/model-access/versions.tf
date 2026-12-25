terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.53"
    }
  }

  provider_meta "aws" {
    user_agent = ["github.com/hansohn/terraform-aws-bedrock"]
  }
}
