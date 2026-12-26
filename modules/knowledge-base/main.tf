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

  managed      = var.type == "MANAGED"
  data_sources = { for k, v in var.data_sources : k => v if var.create }

  # Null when `storage_configuration` is not set, so callers can test each store.
  s3_vectors            = try(var.storage_configuration.s3_vectors_configuration, null)
  opensearch_serverless = try(var.storage_configuration.opensearch_serverless_configuration, null)
  opensearch_managed    = try(var.storage_configuration.opensearch_managed_cluster_configuration, null)
  rds                   = try(var.storage_configuration.rds_configuration, null)

  embedding_dimensions = try(var.embedding_model_configuration.dimensions, null)
  embedding_data_type  = try(var.embedding_model_configuration.embedding_data_type, null)

  s3_sources = {
    for k, v in local.data_sources : k => {
      bucket_arn = "arn:${local.partition}:s3:::${v.s3_configuration.bucket_name}"
      account_id = v.s3_configuration.bucket_owner_account_id != null ? v.s3_configuration.bucket_owner_account_id : local.account_id
      prefixes   = v.s3_configuration.inclusion_prefixes
    } if v.s3_configuration != null
  }

  parsing_model_arns = distinct([
    for v in local.data_sources : v.vector_ingestion_configuration.parsing_configuration.bedrock_foundation_model_configuration.model_arn
    if try(v.vector_ingestion_configuration.parsing_configuration.bedrock_foundation_model_configuration, null) != null
  ])
  data_source_kms_key_arns = [for v in local.data_sources : v.kms_key_arn if v.kms_key_arn != null]

  create_iam_role = var.create && var.create_iam_role
  # A managed knowledge base with no data source needs no permissions, and IAM rejects a
  # policy with no statements. The ARN is tested only when nothing else decides, because it
  # can be unknown at plan time. A conditional is used because Terraform before 1.12
  # evaluates both sides of `||`.
  create_iam_role_policy = local.create_iam_role && (
    local.managed && length(local.s3_sources) + length(var.iam_role_model_arns) +
    length(var.iam_role_source_kms_key_arns) + length(var.source_iam_role_policy_documents) == 0
    ? var.embedding_model_arn != null : true
  )
}

################################################################################
# Knowledge Base
################################################################################

resource "aws_bedrockagent_knowledge_base" "this" {
  count = var.create ? 1 : 0

  region = var.region

  name        = var.name
  description = var.description
  role_arn    = local.create_iam_role ? aws_iam_role.this[0].arn : var.iam_role_arn

  knowledge_base_configuration {
    type = var.type

    dynamic "managed_knowledge_base_configuration" {
      for_each = local.managed ? [1] : []

      content {
        embedding_model_type = var.embedding_model_arn != null ? "CUSTOM" : "MANAGED"
        embedding_model_arn  = var.embedding_model_arn

        dynamic "embedding_model_configuration" {
          for_each = var.embedding_model_arn != null ? [1] : []

          content {
            bedrock_embedding_model_configuration {
              dimensions          = local.embedding_dimensions != null ? local.embedding_dimensions : 1024
              embedding_data_type = local.embedding_data_type != null ? local.embedding_data_type : "FLOAT32"
            }
          }
        }

        dynamic "server_side_encryption_configuration" {
          for_each = var.kms_key_arn != null ? [1] : []

          content {
            kms_key_arn = var.kms_key_arn
          }
        }
      }
    }

    dynamic "vector_knowledge_base_configuration" {
      for_each = local.managed ? [] : [1]

      content {
        embedding_model_arn = var.embedding_model_arn

        dynamic "embedding_model_configuration" {
          for_each = var.embedding_model_configuration != null ? [1] : []

          content {
            bedrock_embedding_model_configuration {
              dimensions          = local.embedding_dimensions
              embedding_data_type = local.embedding_data_type
            }
          }
        }
      }
    }
  }

  dynamic "storage_configuration" {
    for_each = local.s3_vectors != null ? [local.s3_vectors] : []

    content {
      type = "S3_VECTORS"

      s3_vectors_configuration {
        index_arn = storage_configuration.value.index_arn
      }
    }
  }

  dynamic "storage_configuration" {
    for_each = local.opensearch_serverless != null ? [local.opensearch_serverless] : []

    content {
      type = "OPENSEARCH_SERVERLESS"

      opensearch_serverless_configuration {
        collection_arn    = storage_configuration.value.collection_arn
        vector_index_name = storage_configuration.value.vector_index_name

        field_mapping {
          metadata_field = storage_configuration.value.field_mapping.metadata_field
          text_field     = storage_configuration.value.field_mapping.text_field
          vector_field   = storage_configuration.value.field_mapping.vector_field
        }
      }
    }
  }

  dynamic "storage_configuration" {
    for_each = local.opensearch_managed != null ? [local.opensearch_managed] : []

    content {
      type = "OPENSEARCH_MANAGED_CLUSTER"

      opensearch_managed_cluster_configuration {
        domain_arn        = storage_configuration.value.domain_arn
        domain_endpoint   = storage_configuration.value.domain_endpoint
        vector_index_name = storage_configuration.value.vector_index_name

        field_mapping {
          metadata_field = storage_configuration.value.field_mapping.metadata_field
          text_field     = storage_configuration.value.field_mapping.text_field
          vector_field   = storage_configuration.value.field_mapping.vector_field
        }
      }
    }
  }

  dynamic "storage_configuration" {
    for_each = local.rds != null ? [local.rds] : []

    content {
      type = "RDS"

      rds_configuration {
        resource_arn           = storage_configuration.value.resource_arn
        credentials_secret_arn = storage_configuration.value.credentials_secret_arn
        database_name          = storage_configuration.value.database_name
        table_name             = storage_configuration.value.table_name

        field_mapping {
          primary_key_field     = storage_configuration.value.field_mapping.primary_key_field
          vector_field          = storage_configuration.value.field_mapping.vector_field
          text_field            = storage_configuration.value.field_mapping.text_field
          metadata_field        = storage_configuration.value.field_mapping.metadata_field
          custom_metadata_field = storage_configuration.value.field_mapping.custom_metadata_field
        }
      }
    }
  }

  tags = var.tags

  # Bedrock checks access to the vector store at creation, and uses the role to delete
  # data. The policy must exist before the knowledge base and outlive it.
  depends_on = [aws_iam_role_policy.this]
}

################################################################################
# Data Source
################################################################################

resource "aws_bedrockagent_data_source" "this" {
  for_each = local.data_sources

  region = var.region

  knowledge_base_id    = aws_bedrockagent_knowledge_base.this[0].id
  name                 = each.value.name != null ? each.value.name : each.key
  description          = each.value.description
  data_deletion_policy = each.value.data_deletion_policy

  data_source_configuration {
    type = local.managed ? "MANAGED_KNOWLEDGE_BASE_CONNECTOR" : "S3"

    dynamic "s3_configuration" {
      for_each = local.managed ? [] : [each.value.s3_configuration]

      content {
        bucket_arn              = local.s3_sources[each.key].bucket_arn
        bucket_owner_account_id = s3_configuration.value.bucket_owner_account_id
        inclusion_prefixes      = length(s3_configuration.value.inclusion_prefixes) > 0 ? s3_configuration.value.inclusion_prefixes : null
      }
    }

    dynamic "managed_knowledge_base_connector_configuration" {
      for_each = local.managed ? [each.value] : []
      iterator = connector

      content {
        # Bedrock adds its defaults to the document that it returns. The module sends the
        # same defaults, so that they do not show as a change in each plan.
        connector_parameters = connector.value.s3_configuration == null ? connector.value.connector_parameters : jsonencode({
          type    = "S3"
          version = "1"
          connectionConfiguration = {
            bucketName           = connector.value.s3_configuration.bucket_name
            bucketOwnerAccountId = local.s3_sources[each.key].account_id
          }
          aclEnabled = false
          filterConfiguration = merge(
            { maxFileSizeInMegaBytes = "500" },
            length(connector.value.s3_configuration.inclusion_prefixes) > 0 ? {
              inclusionPrefixes = connector.value.s3_configuration.inclusion_prefixes
            } : {},
          )
        })

        dynamic "deletion_protection_configuration" {
          for_each = connector.value.deletion_protection_configuration != null ? [connector.value.deletion_protection_configuration] : []

          content {
            deletion_protection_status    = deletion_protection_configuration.value.deletion_protection_status
            deletion_protection_threshold = deletion_protection_configuration.value.deletion_protection_threshold
          }
        }

        # Bedrock enables image extraction when it is not set. The provider then fails with
        # "inconsistent result after apply", so the module always sends the value.
        media_extraction_configuration {
          dynamic "audio_extraction_configuration" {
            for_each = try(connector.value.media_extraction_configuration.audio_extraction_status, null) != null ? [1] : []

            content {
              audio_extraction_status = connector.value.media_extraction_configuration.audio_extraction_status
            }
          }

          image_extraction_configuration {
            image_extraction_status = try(coalesce(connector.value.media_extraction_configuration.image_extraction_status), "ENABLED")
          }

          dynamic "video_extraction_configuration" {
            for_each = try(connector.value.media_extraction_configuration.video_extraction_status, null) != null ? [1] : []

            content {
              video_extraction_status = connector.value.media_extraction_configuration.video_extraction_status
            }
          }
        }

        dynamic "sync_schedule" {
          for_each = connector.value.sync_schedule != null ? [connector.value.sync_schedule] : []

          content {
            dynamic "daily" {
              for_each = sync_schedule.value.daily ? [1] : []

              content {}
            }

            dynamic "weekly" {
              for_each = sync_schedule.value.weekly != null ? [sync_schedule.value.weekly] : []

              content {
                day_of_week = weekly.value.day_of_week
              }
            }

            dynamic "monthly" {
              for_each = sync_schedule.value.monthly != null ? [sync_schedule.value.monthly] : []

              content {
                day_of_month {
                  day_number = monthly.value.day_number

                  dynamic "last_day_of_month" {
                    for_each = monthly.value.last_day_of_month ? [1] : []

                    content {}
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  dynamic "server_side_encryption_configuration" {
    for_each = each.value.kms_key_arn != null ? [1] : []

    content {
      kms_key_arn = each.value.kms_key_arn
    }
  }

  dynamic "vector_ingestion_configuration" {
    for_each = each.value.vector_ingestion_configuration != null ? [each.value.vector_ingestion_configuration] : []
    iterator = ingestion

    content {
      dynamic "chunking_configuration" {
        for_each = ingestion.value.chunking_configuration != null ? [ingestion.value.chunking_configuration] : []
        iterator = chunking

        content {
          chunking_strategy = chunking.value.chunking_strategy

          dynamic "fixed_size_chunking_configuration" {
            for_each = chunking.value.fixed_size_chunking_configuration != null ? [chunking.value.fixed_size_chunking_configuration] : []

            content {
              max_tokens         = fixed_size_chunking_configuration.value.max_tokens
              overlap_percentage = fixed_size_chunking_configuration.value.overlap_percentage
            }
          }

          dynamic "hierarchical_chunking_configuration" {
            for_each = chunking.value.hierarchical_chunking_configuration != null ? [chunking.value.hierarchical_chunking_configuration] : []

            content {
              overlap_tokens = hierarchical_chunking_configuration.value.overlap_tokens

              # The first level is the parent and the second is the child.
              level_configuration {
                max_tokens = hierarchical_chunking_configuration.value.parent_max_tokens
              }

              level_configuration {
                max_tokens = hierarchical_chunking_configuration.value.child_max_tokens
              }
            }
          }

          dynamic "semantic_chunking_configuration" {
            for_each = chunking.value.semantic_chunking_configuration != null ? [chunking.value.semantic_chunking_configuration] : []

            content {
              breakpoint_percentile_threshold = semantic_chunking_configuration.value.breakpoint_percentile_threshold
              buffer_size                     = semantic_chunking_configuration.value.buffer_size
              max_token                       = semantic_chunking_configuration.value.max_token
            }
          }
        }
      }

      dynamic "parsing_configuration" {
        for_each = ingestion.value.parsing_configuration != null ? [ingestion.value.parsing_configuration] : []
        iterator = parsing

        content {
          parsing_strategy = parsing.value.parsing_strategy

          dynamic "bedrock_foundation_model_configuration" {
            for_each = parsing.value.bedrock_foundation_model_configuration != null ? [parsing.value.bedrock_foundation_model_configuration] : []
            iterator = model

            content {
              model_arn        = model.value.model_arn
              parsing_modality = model.value.parsing_modality

              dynamic "parsing_prompt" {
                for_each = model.value.parsing_prompt_string != null ? [1] : []

                content {
                  parsing_prompt_string = model.value.parsing_prompt_string
                }
              }
            }
          }
        }
      }
    }
  }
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

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${local.partition}:bedrock:${local.region}:${local.account_id}:knowledge-base/*"]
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

data "aws_iam_policy_document" "this" {
  count = local.create_iam_role_policy ? 1 : 0

  source_policy_documents = var.source_iam_role_policy_documents

  dynamic "statement" {
    for_each = var.embedding_model_arn != null || length(local.parsing_model_arns) + length(var.iam_role_model_arns) > 0 ? [1] : []

    content {
      sid     = "InvokeModels"
      actions = ["bedrock:InvokeModel"]
      resources = distinct(concat(
        var.embedding_model_arn != null ? [var.embedding_model_arn] : [],
        local.parsing_model_arns,
        var.iam_role_model_arns,
      ))
    }
  }

  # One pair of statements per bucket owner. They have no `sid`, because each must be unique.
  dynamic "statement" {
    for_each = { for v in local.s3_sources : v.account_id => v.bucket_arn... }

    content {
      actions   = ["s3:ListBucket"]
      resources = distinct(statement.value)

      condition {
        test     = "StringEquals"
        variable = "aws:ResourceAccount"
        values   = [statement.key]
      }
    }
  }

  dynamic "statement" {
    for_each = {
      for v in local.s3_sources : v.account_id => [
        for prefix in(length(v.prefixes) > 0 ? v.prefixes : [""]) : "${v.bucket_arn}/${prefix}*"
      ]...
    }

    content {
      actions   = ["s3:GetObject"]
      resources = distinct(flatten(statement.value))

      condition {
        test     = "StringEquals"
        variable = "aws:ResourceAccount"
        values   = [statement.key]
      }
    }
  }

  dynamic "statement" {
    for_each = length(var.iam_role_source_kms_key_arns) > 0 ? [1] : []

    content {
      sid       = "DecryptSourceObjects"
      actions   = ["kms:Decrypt"]
      resources = var.iam_role_source_kms_key_arns

      condition {
        test     = "StringEquals"
        variable = "kms:ViaService"
        values   = ["s3.${local.region}.amazonaws.com"]
      }
    }
  }

  dynamic "statement" {
    for_each = length(local.data_source_kms_key_arns) > 0 ? [1] : []

    content {
      sid       = "EncryptTransientData"
      actions   = ["kms:GenerateDataKey", "kms:Decrypt"]
      resources = distinct(local.data_source_kms_key_arns)
    }
  }

  dynamic "statement" {
    for_each = local.s3_vectors != null ? [local.s3_vectors] : []

    content {
      sid = "S3VectorsIndex"
      actions = [
        "s3vectors:PutVectors",
        "s3vectors:GetVectors",
        "s3vectors:DeleteVectors",
        "s3vectors:QueryVectors",
        "s3vectors:GetIndex",
      ]
      resources = [statement.value.index_arn]
    }
  }

  dynamic "statement" {
    for_each = local.opensearch_serverless != null ? [local.opensearch_serverless] : []

    content {
      sid       = "OpenSearchServerlessCollection"
      actions   = ["aoss:APIAccessAll"]
      resources = [statement.value.collection_arn]
    }
  }

  dynamic "statement" {
    for_each = local.opensearch_managed != null ? [local.opensearch_managed] : []

    content {
      sid     = "OpenSearchIndex"
      actions = ["es:ESHttpGet", "es:ESHttpPost", "es:ESHttpPut", "es:ESHttpDelete"]
      resources = [
        "${statement.value.domain_arn}/${statement.value.vector_index_name}",
        "${statement.value.domain_arn}/${statement.value.vector_index_name}/*",
      ]
    }
  }

  dynamic "statement" {
    for_each = local.opensearch_managed != null ? [local.opensearch_managed] : []

    content {
      sid       = "OpenSearchDescribeDomain"
      actions   = ["es:DescribeDomain"]
      resources = [statement.value.domain_arn]
    }
  }

  dynamic "statement" {
    for_each = local.rds != null ? [local.rds] : []

    content {
      sid       = "RdsCluster"
      actions   = ["rds:DescribeDBClusters", "rds-data:BatchExecuteStatement", "rds-data:ExecuteStatement"]
      resources = [statement.value.resource_arn]
    }
  }

  dynamic "statement" {
    for_each = local.rds != null ? [local.rds] : []

    content {
      sid       = "RdsCredentials"
      actions   = ["secretsmanager:GetSecretValue"]
      resources = [statement.value.credentials_secret_arn]
    }
  }
}

resource "aws_iam_role_policy" "this" {
  count = local.create_iam_role_policy ? 1 : 0

  name   = "knowledge-base"
  role   = aws_iam_role.this[0].id
  policy = data.aws_iam_policy_document.this[0].json
}
