################################################################################
# Knowledge Base
################################################################################

output "knowledge_base_id" {
  description = "ID of the knowledge base. Use it to retrieve data and to start an ingestion job"
  value       = try(aws_bedrockagent_knowledge_base.this[0].id, null)
}

output "knowledge_base_arn" {
  description = "ARN of the knowledge base"
  value       = try(aws_bedrockagent_knowledge_base.this[0].arn, null)
}

output "kms_key_statements" {
  description = "KMS key policy statements that let identities in this account create a `MANAGED` knowledge base with a customer managed key, in the shape the `terraform-aws-modules/kms` module's `key_statements` input takes. The identity that runs Terraform also needs these permissions in its IAM policy"
  value = var.create && local.managed ? [
    {
      sid       = "BedrockKnowledgeBaseCreateGrant"
      actions   = ["kms:CreateGrant"]
      resources = ["*"]
      principals = [
        { type = "AWS", identifiers = ["arn:${local.partition}:iam::${local.account_id}:root"] },
      ]
      condition = [
        {
          test     = "StringEquals"
          variable = "kms:ViaService"
          values   = ["bedrock.${local.region}.amazonaws.com"]
        },
        {
          test     = "ForAllValues:StringEquals"
          variable = "kms:GrantOperations"
          values   = ["CreateGrant", "GenerateDataKey", "GenerateDataKeyWithoutPlaintext", "DescribeKey", "Encrypt", "Decrypt"]
        },
      ]
    },
    {
      sid       = "BedrockKnowledgeBaseUseKey"
      actions   = ["kms:GenerateDataKey", "kms:Decrypt"]
      resources = ["*"]
      principals = [
        { type = "AWS", identifiers = ["arn:${local.partition}:iam::${local.account_id}:root"] },
      ]
      condition = [
        {
          test     = "StringEquals"
          variable = "kms:ViaService"
          values   = ["bedrock.${local.region}.amazonaws.com"]
        },
      ]
    },
  ] : []
}

################################################################################
# Data Source
################################################################################

output "data_source_ids" {
  description = "Map of data source keys to data source IDs"
  value       = { for k, v in aws_bedrockagent_data_source.this : k => v.data_source_id }
}

################################################################################
# IAM Role
################################################################################

output "iam_role_name" {
  description = "Name of the IAM role that Bedrock assumes"
  value       = try(aws_iam_role.this[0].name, null)
}

output "iam_role_arn" {
  description = "ARN of the IAM role that Bedrock assumes"
  value       = local.create_iam_role ? try(aws_iam_role.this[0].arn, null) : (var.create ? var.iam_role_arn : null)
}

output "iam_role_unique_id" {
  description = "Stable and unique string identifying the IAM role"
  value       = try(aws_iam_role.this[0].unique_id, null)
}
