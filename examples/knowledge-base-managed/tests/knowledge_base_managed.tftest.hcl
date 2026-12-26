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

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/bedrock-knowledge-base-1"
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = {
      id  = "documents"
      arn = "arn:aws:s3:::documents"
    }
  }

  mock_resource "aws_bedrockagent_knowledge_base" {
    defaults = {
      id = "KB12345678"
    }
  }

  mock_resource "aws_bedrockagent_data_source" {
    defaults = {
      data_source_id = "DS12345678"
    }
  }

  mock_resource "aws_kms_key" {
    defaults = {
      arn = "arn:aws:kms:us-east-1:123456789012:key/kb"
    }
  }
}

run "default" {
  command = apply

  assert {
    condition     = output.knowledge_base_id == "KB12345678" && output.data_source_id == "DS12345678"
    error_message = "The knowledge base and its data source should be created."
  }

  assert {
    condition     = length(module.knowledge_base.kms_key_statements) == 2
    error_message = "The key policy should let Bedrock use the key."
  }
}
