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

  # The mocked provider cannot render policy JSON; give documents a valid body so
  # resources that consume them can be applied.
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

  mock_resource "aws_bedrockagent_knowledge_base" {
    defaults = {
      arn = "arn:aws:bedrock:us-east-1:123456789012:knowledge-base/KB12345678"
      id  = "KB12345678"
    }
  }
}

variables {
  name = "docs"
  tags = {
    Environment = "test"
  }
}

run "disabled" {
  command = plan

  variables {
    create       = false
    name         = ""
    data_sources = { docs = { s3_configuration = { bucket_name = "docs" } } }
  }

  assert {
    condition     = length(aws_bedrockagent_knowledge_base.this) == 0 && length(aws_bedrockagent_data_source.this) == 0 && length(aws_iam_role.this) == 0
    error_message = "No resources should be planned when create is false."
  }

  assert {
    condition     = length(output.kms_key_statements) == 0 && output.iam_role_arn == null
    error_message = "Outputs should be empty when create is false."
  }
}

run "managed_defaults" {
  command = apply

  assert {
    condition     = aws_bedrockagent_knowledge_base.this[0].knowledge_base_configuration[0].type == "MANAGED" && aws_bedrockagent_knowledge_base.this[0].knowledge_base_configuration[0].managed_knowledge_base_configuration[0].embedding_model_type == "MANAGED"
    error_message = "The default should be a managed store with a managed embedding model."
  }

  assert {
    condition     = length(aws_bedrockagent_knowledge_base.this[0].storage_configuration) == 0
    error_message = "A managed knowledge base should have no storage configuration."
  }

  assert {
    condition     = length(aws_iam_role_policy.this) == 0
    error_message = "A managed knowledge base with no data source needs no role policy."
  }

  assert {
    condition     = aws_bedrockagent_knowledge_base.this[0].tags == tomap({ Environment = "test" }) && aws_iam_role.this[0].tags == tomap({ Environment = "test" })
    error_message = "The knowledge base and the role should carry the module tags."
  }

  assert {
    condition     = one([for c in data.aws_iam_policy_document.assume_role[0].statement[0].condition : c.values if c.variable == "aws:SourceArn"]) == tolist(["arn:aws:bedrock:us-east-1:123456789012:knowledge-base/*"])
    error_message = "Only knowledge bases in this account and Region should assume the role."
  }
}

run "managed_s3_source" {
  command = apply

  variables {
    kms_key_arn                  = "arn:aws:kms:us-east-1:123456789012:key/kb"
    iam_role_source_kms_key_arns = ["arn:aws:kms:us-east-1:123456789012:key/docs"]
    data_sources = {
      docs = {
        s3_configuration = {
          bucket_name        = "docs"
          inclusion_prefixes = ["public/"]
        }
        sync_schedule = { weekly = { day_of_week = "MONDAY" } }
        vector_ingestion_configuration = {
          parsing_configuration = { parsing_strategy = "SMART_PARSING" }
        }
      }
      partner = {
        name = "partner-docs"
        s3_configuration = {
          bucket_name             = "partner"
          bucket_owner_account_id = "210987654321"
        }
        sync_schedule = { monthly = { last_day_of_month = true } }
      }
    }
  }

  assert {
    condition     = aws_bedrockagent_knowledge_base.this[0].knowledge_base_configuration[0].managed_knowledge_base_configuration[0].server_side_encryption_configuration[0].kms_key_arn == "arn:aws:kms:us-east-1:123456789012:key/kb"
    error_message = "The managed store should use the customer managed key."
  }

  assert {
    condition = jsondecode(aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].connector_parameters) == {
      type                    = "S3"
      version                 = "1"
      connectionConfiguration = { bucketName = "docs", bucketOwnerAccountId = "123456789012" }
      aclEnabled              = false
      filterConfiguration     = { maxFileSizeInMegaBytes = "500", inclusionPrefixes = ["public/"] }
    }
    error_message = "The S3 configuration should become connector parameters."
  }

  assert {
    condition     = jsondecode(aws_bedrockagent_data_source.this["partner"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].connector_parameters).connectionConfiguration.bucketOwnerAccountId == "210987654321"
    error_message = "A cross-account bucket should name its owner."
  }

  assert {
    condition     = aws_bedrockagent_data_source.this["docs"].name == "docs" && aws_bedrockagent_data_source.this["partner"].name == "partner-docs"
    error_message = "The name should default to the map key."
  }

  assert {
    condition     = aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].sync_schedule[0].weekly[0].day_of_week == "MONDAY" && length(aws_bedrockagent_data_source.this["partner"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].sync_schedule[0].monthly[0].day_of_month[0].last_day_of_month) == 1
    error_message = "The sync schedules should be set."
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.this[0].statement :
      s.resources == toset(one(s.condition).values == tolist(["210987654321"]) ? ["arn:aws:s3:::partner/*"] : ["arn:aws:s3:::docs/public/*"])
      if s.actions == toset(["s3:GetObject"])
    ])
    error_message = "The role should read only the listed prefixes, per bucket owner."
  }

  assert {
    condition     = length([for s in data.aws_iam_policy_document.this[0].statement : s if s.actions == toset(["s3:GetObject"])]) == 2
    error_message = "Each bucket owner should have its own statement."
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.this[0].statement : one(s.condition).values if s.sid == "DecryptSourceObjects"]) == tolist(["s3.us-east-1.amazonaws.com"])
    error_message = "The role should use source keys only through S3."
  }

  assert {
    condition     = !anytrue([for s in data.aws_iam_policy_document.this[0].statement : s.sid == "InvokeModels"])
    error_message = "The managed embedding model needs no invoke permission."
  }
}

run "managed_custom_embedding" {
  command = apply

  variables {
    embedding_model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
  }

  assert {
    condition     = aws_bedrockagent_knowledge_base.this[0].knowledge_base_configuration[0].managed_knowledge_base_configuration[0].embedding_model_type == "CUSTOM" && aws_bedrockagent_knowledge_base.this[0].knowledge_base_configuration[0].managed_knowledge_base_configuration[0].embedding_model_configuration[0].bedrock_embedding_model_configuration[0].dimensions == 1024
    error_message = "A custom embedding model should default to 1024 dimensions."
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.this[0].statement : s.resources if s.sid == "InvokeModels"]) == toset(["arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"])
    error_message = "The role should invoke only the embedding model."
  }
}

run "managed_other_connector" {
  command = apply

  variables {
    data_sources = {
      web = { connector_parameters = "{\"type\":\"WEB_CRAWLER\",\"version\":\"1\"}" }
    }
  }

  assert {
    condition     = jsondecode(aws_bedrockagent_data_source.this["web"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].connector_parameters).type == "WEB_CRAWLER"
    error_message = "Connector parameters should pass through."
  }
}

run "vector_s3_vectors" {
  command = apply

  variables {
    type                          = "VECTOR"
    embedding_model_arn           = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    embedding_model_configuration = { dimensions = 512 }
    storage_configuration = {
      s3_vectors_configuration = { index_arn = "arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs" }
    }
    data_sources = {
      docs = {
        kms_key_arn      = "arn:aws:kms:us-east-1:123456789012:key/transient"
        s3_configuration = { bucket_name = "docs" }
        vector_ingestion_configuration = {
          chunking_configuration = {
            chunking_strategy = "HIERARCHICAL"
            hierarchical_chunking_configuration = {
              overlap_tokens    = 60
              parent_max_tokens = 1500
              child_max_tokens  = 300
            }
          }
          parsing_configuration = {
            parsing_strategy                       = "BEDROCK_FOUNDATION_MODEL"
            bedrock_foundation_model_configuration = { model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example.parse-v1" }
          }
        }
      }
    }
  }

  assert {
    condition     = one(aws_bedrockagent_knowledge_base.this[0].storage_configuration).type == "S3_VECTORS" && length(aws_bedrockagent_knowledge_base.this[0].knowledge_base_configuration[0].managed_knowledge_base_configuration) == 0
    error_message = "The knowledge base should use the S3 Vectors index."
  }

  assert {
    condition     = aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].type == "S3" && aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].s3_configuration[0].bucket_arn == "arn:aws:s3:::docs"
    error_message = "A VECTOR knowledge base should use the S3 data source type."
  }

  assert {
    condition     = [for l in aws_bedrockagent_data_source.this["docs"].vector_ingestion_configuration[0].chunking_configuration[0].hierarchical_chunking_configuration[0].level_configuration : l.max_tokens] == [1500, 300]
    error_message = "The parent level should come before the child level."
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.this[0].statement : s.resources if s.sid == "InvokeModels"]) == toset(["arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1", "arn:aws:bedrock:us-east-1::foundation-model/example.parse-v1"])
    error_message = "The role should invoke the embedding and parsing models."
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.this[0].statement : s.resources if s.sid == "S3VectorsIndex"]) == toset(["arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs"])
    error_message = "The role should use only the configured index."
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.this[0].statement : s.resources if s.sid == "EncryptTransientData"]) == toset(["arn:aws:kms:us-east-1:123456789012:key/transient"])
    error_message = "The role should use the transient data key."
  }

  assert {
    condition     = length(output.kms_key_statements) == 0
    error_message = "The key policy statements only apply to a managed knowledge base."
  }
}

run "vector_opensearch_serverless" {
  command = apply

  variables {
    type                = "VECTOR"
    embedding_model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    storage_configuration = {
      opensearch_serverless_configuration = {
        collection_arn    = "arn:aws:aoss:us-east-1:123456789012:collection/abc"
        vector_index_name = "docs"
      }
    }
  }

  assert {
    condition     = one(aws_bedrockagent_knowledge_base.this[0].storage_configuration).type == "OPENSEARCH_SERVERLESS" && one([for s in data.aws_iam_policy_document.this[0].statement : s.resources if s.sid == "OpenSearchServerlessCollection"]) == toset(["arn:aws:aoss:us-east-1:123456789012:collection/abc"])
    error_message = "The knowledge base and the role should use the collection."
  }
}

run "vector_opensearch_managed" {
  command = apply

  variables {
    type                = "VECTOR"
    embedding_model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    storage_configuration = {
      opensearch_managed_cluster_configuration = {
        domain_arn        = "arn:aws:es:us-east-1:123456789012:domain/kb"
        domain_endpoint   = "https://search-kb.us-east-1.es.amazonaws.com"
        vector_index_name = "docs"
      }
    }
  }

  assert {
    condition     = one(aws_bedrockagent_knowledge_base.this[0].storage_configuration).type == "OPENSEARCH_MANAGED_CLUSTER" && one([for s in data.aws_iam_policy_document.this[0].statement : s.resources if s.sid == "OpenSearchIndex"]) == toset(["arn:aws:es:us-east-1:123456789012:domain/kb/docs", "arn:aws:es:us-east-1:123456789012:domain/kb/docs/*"])
    error_message = "The role should use only the configured index."
  }
}

run "vector_rds" {
  command = apply

  variables {
    type                = "VECTOR"
    embedding_model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    storage_configuration = {
      rds_configuration = {
        resource_arn           = "arn:aws:rds:us-east-1:123456789012:cluster:kb"
        credentials_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:kb"
        database_name          = "kb"
        table_name             = "bedrock_integration.bedrock_kb"
      }
    }
  }

  assert {
    condition     = one(aws_bedrockagent_knowledge_base.this[0].storage_configuration).type == "RDS" && one([for s in data.aws_iam_policy_document.this[0].statement : s.resources if s.sid == "RdsCredentials"]) == toset(["arn:aws:secretsmanager:us-east-1:123456789012:secret:kb"])
    error_message = "The role should read only the database secret."
  }
}

run "existing_role" {
  command = apply

  variables {
    create_iam_role = false
    iam_role_arn    = "arn:aws:iam::123456789012:role/existing"
  }

  assert {
    condition     = length(aws_iam_role.this) == 0 && aws_bedrockagent_knowledge_base.this[0].role_arn == "arn:aws:iam::123456789012:role/existing" && output.iam_role_arn == "arn:aws:iam::123456789012:role/existing"
    error_message = "The knowledge base should use the existing role."
  }
}

run "requires_name" {
  command = plan

  variables {
    name = ""
  }

  expect_failures = [var.name]
}

run "existing_role_requires_arn" {
  command = plan

  variables {
    create_iam_role = false
  }

  expect_failures = [var.iam_role_arn]
}

run "vector_requires_storage" {
  command = plan

  variables {
    type                = "VECTOR"
    embedding_model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
  }

  expect_failures = [var.storage_configuration]
}

run "vector_requires_embedding_model" {
  command = plan

  variables {
    type                  = "VECTOR"
    storage_configuration = { s3_vectors_configuration = { index_arn = "arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs" } }
  }

  expect_failures = [var.embedding_model_arn]
}

run "vector_rejects_two_stores" {
  command = plan

  variables {
    type                = "VECTOR"
    embedding_model_arn = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    storage_configuration = {
      s3_vectors_configuration            = { index_arn = "arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs" }
      opensearch_serverless_configuration = { collection_arn = "arn:aws:aoss:us-east-1:123456789012:collection/abc", vector_index_name = "docs" }
    }
  }

  expect_failures = [var.storage_configuration]
}

run "vector_rejects_kms_key" {
  command = plan

  variables {
    type                  = "VECTOR"
    embedding_model_arn   = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    storage_configuration = { s3_vectors_configuration = { index_arn = "arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs" } }
    kms_key_arn           = "arn:aws:kms:us-east-1:123456789012:key/kb"
  }

  expect_failures = [var.kms_key_arn]
}

run "vector_rejects_sync_schedule" {
  command = plan

  variables {
    type                  = "VECTOR"
    embedding_model_arn   = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    storage_configuration = { s3_vectors_configuration = { index_arn = "arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs" } }
    data_sources          = { docs = { s3_configuration = { bucket_name = "docs" }, sync_schedule = { daily = true } } }
  }

  expect_failures = [var.data_sources]
}

run "managed_rejects_storage" {
  command = plan

  variables {
    storage_configuration = { s3_vectors_configuration = { index_arn = "arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs" } }
  }

  expect_failures = [var.storage_configuration]
}

run "managed_rejects_dimensions" {
  command = plan

  variables {
    embedding_model_arn           = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    embedding_model_configuration = { dimensions = 512 }
  }

  expect_failures = [var.embedding_model_configuration]
}

run "managed_rejects_semantic_chunking" {
  command = plan

  variables {
    data_sources = {
      docs = {
        s3_configuration               = { bucket_name = "docs" }
        vector_ingestion_configuration = { chunking_configuration = { chunking_strategy = "SEMANTIC" } }
      }
    }
  }

  expect_failures = [var.data_sources]
}

run "data_source_requires_one_configuration" {
  command = plan

  variables {
    data_sources = { docs = {} }
  }

  expect_failures = [var.data_sources]
}

run "sync_schedule_requires_one_frequency" {
  command = plan

  variables {
    data_sources = { docs = { s3_configuration = { bucket_name = "docs" }, sync_schedule = { daily = true, weekly = { day_of_week = "MONDAY" } } } }
  }

  expect_failures = [var.data_sources]
}

run "vector_rejects_two_prefixes" {
  command = plan

  variables {
    type                  = "VECTOR"
    embedding_model_arn   = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    storage_configuration = { s3_vectors_configuration = { index_arn = "arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs" } }
    data_sources          = { docs = { s3_configuration = { bucket_name = "docs", inclusion_prefixes = ["a/", "b/"] } } }
  }

  expect_failures = [var.data_sources]
}

run "managed_rejects_parsing_strategy" {
  command = plan

  variables {
    data_sources = {
      docs = {
        s3_configuration               = { bucket_name = "docs" }
        vector_ingestion_configuration = { parsing_configuration = { parsing_strategy = "BEDROCK_FOUNDATION_MODEL" } }
      }
    }
  }

  expect_failures = [var.data_sources]
}

run "managed_rejects_data_source_kms_key" {
  command = plan

  variables {
    data_sources = { docs = { s3_configuration = { bucket_name = "docs" }, kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/transient" } }
  }

  expect_failures = [var.data_sources]
}

run "monthly_schedule_requires_a_day" {
  command = plan

  variables {
    data_sources = { docs = { s3_configuration = { bucket_name = "docs" }, sync_schedule = { monthly = {} } } }
  }

  expect_failures = [var.data_sources]
}

run "monthly_schedule_rejects_two_days" {
  command = plan

  variables {
    data_sources = { docs = { s3_configuration = { bucket_name = "docs" }, sync_schedule = { monthly = { day_number = 1, last_day_of_month = true } } } }
  }

  expect_failures = [var.data_sources]
}

run "embedding_configuration_requires_a_model" {
  command = plan

  variables {
    embedding_model_configuration = { dimensions = 1024 }
  }

  expect_failures = [var.embedding_model_configuration]
}

run "managed_source_options" {
  command = apply

  variables {
    iam_role_model_arns = ["arn:aws:bedrock:us-west-2::foundation-model/example.embed-v1"]
    data_sources = {
      docs = {
        s3_configuration                  = { bucket_name = "docs" }
        sync_schedule                     = { daily = true }
        deletion_protection_configuration = { deletion_protection_status = "ENABLED", deletion_protection_threshold = 20 }
        media_extraction_configuration    = { image_extraction_status = "ENABLED" }
        vector_ingestion_configuration = {
          chunking_configuration = {
            chunking_strategy                 = "FIXED_SIZE"
            fixed_size_chunking_configuration = { max_tokens = 300, overlap_percentage = 20 }
          }
        }
      }
    }
  }

  assert {
    condition     = length(aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].sync_schedule[0].daily) == 1
    error_message = "The daily schedule should be set."
  }

  assert {
    condition     = aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].deletion_protection_configuration[0].deletion_protection_threshold == 20 && aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].media_extraction_configuration[0].image_extraction_configuration[0].image_extraction_status == "ENABLED"
    error_message = "The connector options should be set."
  }

  assert {
    condition     = aws_bedrockagent_data_source.this["docs"].vector_ingestion_configuration[0].chunking_configuration[0].fixed_size_chunking_configuration[0].max_tokens == 300
    error_message = "The chunk size should be set."
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.this[0].statement : s.resources if s.sid == "InvokeModels"]) == toset(["arn:aws:bedrock:us-west-2::foundation-model/example.embed-v1"])
    error_message = "The role should invoke the additional models."
  }
}

run "semantic_chunking" {
  command = apply

  variables {
    type                  = "VECTOR"
    embedding_model_arn   = "arn:aws:bedrock:us-east-1::foundation-model/example.embed-v1"
    storage_configuration = { s3_vectors_configuration = { index_arn = "arn:aws:s3vectors:us-east-1:123456789012:bucket/kb/index/docs" } }
    data_sources = {
      docs = {
        s3_configuration = { bucket_name = "docs" }
        vector_ingestion_configuration = {
          chunking_configuration = {
            chunking_strategy               = "SEMANTIC"
            semantic_chunking_configuration = { breakpoint_percentile_threshold = 95, buffer_size = 1, max_token = 300 }
          }
        }
      }
    }
  }

  assert {
    condition     = aws_bedrockagent_data_source.this["docs"].vector_ingestion_configuration[0].chunking_configuration[0].semantic_chunking_configuration[0].max_token == 300
    error_message = "The semantic chunking settings should be set."
  }
}

# ARNs from resources in the same apply are unknown at plan time.
run "unknown_arns" {
  command = plan

  module {
    source = "./tests/fixtures/unknown-arns"
  }
}

run "managed_image_extraction_default" {
  command = apply

  variables {
    data_sources = { docs = { s3_configuration = { bucket_name = "docs" } } }
  }

  assert {
    condition     = aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].media_extraction_configuration[0].image_extraction_configuration[0].image_extraction_status == "ENABLED"
    error_message = "Image extraction should be sent, because Bedrock enables it by default."
  }
}

run "managed_image_extraction_disabled" {
  command = apply

  variables {
    data_sources = {
      docs = {
        s3_configuration               = { bucket_name = "docs" }
        media_extraction_configuration = { audio_extraction_status = "ENABLED", image_extraction_status = "DISABLED" }
      }
    }
  }

  assert {
    condition     = aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].media_extraction_configuration[0].image_extraction_configuration[0].image_extraction_status == "DISABLED" && aws_bedrockagent_data_source.this["docs"].data_source_configuration[0].managed_knowledge_base_connector_configuration[0].media_extraction_configuration[0].audio_extraction_configuration[0].audio_extraction_status == "ENABLED"
    error_message = "The media extraction settings should be set."
  }
}
