variable "create" {
  description = "Determines whether resources will be created (affects all resources)"
  type        = bool
  default     = true
}

variable "region" {
  description = "Region where the resource(s) will be managed. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

variable "tags" {
  description = "A map of tags to add to all resources"
  type        = map(string)
  default     = {}
}

################################################################################
# Knowledge Base
################################################################################

variable "name" {
  description = "Name of the knowledge base"
  type        = string
  default     = ""

  validation {
    condition     = !var.create || var.name != ""
    error_message = "`name` is required when `create` is `true`."
  }
}

variable "description" {
  description = "Description of the knowledge base"
  type        = string
  default     = null
}

variable "type" {
  description = "Type of knowledge base. `MANAGED` uses a vector store that Bedrock runs. `VECTOR` uses the vector store in `storage_configuration`. Changing this forces a new knowledge base"
  type        = string
  default     = "MANAGED"

  validation {
    condition     = contains(["MANAGED", "VECTOR"], var.type)
    error_message = "`type` must be `MANAGED` or `VECTOR`."
  }
}

variable "kms_key_arn" {
  description = "ARN of the KMS key used to encrypt a `MANAGED` knowledge base. The identity that runs Terraform must be able to use the key (see the `kms_key_statements` output). Changing this forces a new knowledge base"
  type        = string
  default     = null

  validation {
    condition     = var.kms_key_arn == null || var.type == "MANAGED"
    error_message = "`kms_key_arn` only applies when `type` is `MANAGED`. Encrypt a `VECTOR` knowledge base in its own vector store."
  }
}

variable "embedding_model_arn" {
  description = "ARN of the embedding model. Required when `type` is `VECTOR`. A `MANAGED` knowledge base uses an embedding model that Bedrock manages when this is not set. If the ARN comes from a resource in the same apply, a `MANAGED` knowledge base also needs a data source or `iam_role_model_arns`. Changing this forces a new knowledge base"
  type        = string
  default     = null

  validation {
    condition     = !var.create || var.type != "VECTOR" || var.embedding_model_arn != null
    error_message = "`embedding_model_arn` is required when `type` is `VECTOR`."
  }
}

variable "embedding_model_configuration" {
  description = "Vector settings of `embedding_model_arn`. `dimensions` must match the vector index. A `MANAGED` knowledge base only supports 1024 dimensions and `FLOAT32`, which are the defaults for that type. Changing this forces a new knowledge base"
  type = object({
    dimensions          = optional(number)
    embedding_data_type = optional(string)
  })
  default = null

  validation {
    condition     = var.embedding_model_configuration == null || var.embedding_model_arn != null
    error_message = "`embedding_model_configuration` requires `embedding_model_arn`."
  }

  validation {
    condition = var.type != "MANAGED" || var.embedding_model_configuration == null || (
      try(coalesce(var.embedding_model_configuration.dimensions, 1024), 1024) == 1024 &&
      try(coalesce(var.embedding_model_configuration.embedding_data_type, "FLOAT32"), "FLOAT32") == "FLOAT32"
    )
    error_message = "A `MANAGED` knowledge base only supports 1024 dimensions and the `FLOAT32` data type."
  }
}

variable "storage_configuration" {
  description = "Existing vector store of a `VECTOR` knowledge base. Set exactly one block. The field mapping defaults are the names that the AWS documentation uses. Changing this forces a new knowledge base"
  type = object({
    s3_vectors_configuration = optional(object({
      index_arn = string
    }))
    opensearch_serverless_configuration = optional(object({
      collection_arn    = string
      vector_index_name = string
      field_mapping = optional(object({
        metadata_field = optional(string, "AMAZON_BEDROCK_METADATA")
        text_field     = optional(string, "AMAZON_BEDROCK_TEXT_CHUNK")
        vector_field   = optional(string, "bedrock-knowledge-base-default-vector")
      }), {})
    }))
    opensearch_managed_cluster_configuration = optional(object({
      domain_arn        = string
      domain_endpoint   = string
      vector_index_name = string
      field_mapping = optional(object({
        metadata_field = optional(string, "AMAZON_BEDROCK_METADATA")
        text_field     = optional(string, "AMAZON_BEDROCK_TEXT_CHUNK")
        vector_field   = optional(string, "bedrock-knowledge-base-default-vector")
      }), {})
    }))
    rds_configuration = optional(object({
      resource_arn           = string
      credentials_secret_arn = string
      database_name          = string
      table_name             = string
      field_mapping = optional(object({
        primary_key_field     = optional(string, "id")
        vector_field          = optional(string, "embedding")
        text_field            = optional(string, "chunks")
        metadata_field        = optional(string, "metadata")
        custom_metadata_field = optional(string)
      }), {})
    }))
  })
  default = null

  validation {
    condition     = var.storage_configuration == null || var.type == "VECTOR"
    error_message = "`storage_configuration` only applies when `type` is `VECTOR`. Bedrock runs the vector store of a `MANAGED` knowledge base."
  }

  validation {
    condition = !var.create || var.type != "VECTOR" || length([
      for config in try(values(var.storage_configuration), []) : true if config != null
    ]) == 1
    error_message = "Exactly one block of `storage_configuration` is required when `type` is `VECTOR`."
  }
}

################################################################################
# Data Source
################################################################################

variable "data_sources" {
  description = "Map of data sources to create. The key is the default name. Set `s3_configuration`, or `connector_parameters` (JSON) for any other connector of a `MANAGED` knowledge base. `sync_schedule`, `deletion_protection_configuration` and `media_extraction_configuration` only apply to `MANAGED`. `kms_key_arn` encrypts transient ingestion data and only applies to `VECTOR`. Image extraction is `ENABLED` by default for `MANAGED`, as in Bedrock. A `VECTOR` data source accepts one `inclusion_prefixes` entry. Terraform does not start an ingestion job. Changing `name` or `vector_ingestion_configuration` forces a new data source"
  type = map(object({
    name                 = optional(string)
    description          = optional(string)
    data_deletion_policy = optional(string)
    kms_key_arn          = optional(string)
    s3_configuration = optional(object({
      bucket_name             = string
      bucket_owner_account_id = optional(string)
      inclusion_prefixes      = optional(list(string), [])
    }))
    connector_parameters = optional(string)
    sync_schedule = optional(object({
      daily = optional(bool, false)
      weekly = optional(object({
        day_of_week = string
      }))
      monthly = optional(object({
        day_number        = optional(number)
        last_day_of_month = optional(bool, false)
      }))
    }))
    deletion_protection_configuration = optional(object({
      deletion_protection_status    = string
      deletion_protection_threshold = optional(number)
    }))
    media_extraction_configuration = optional(object({
      audio_extraction_status = optional(string)
      image_extraction_status = optional(string)
      video_extraction_status = optional(string)
    }))
    vector_ingestion_configuration = optional(object({
      chunking_configuration = optional(object({
        chunking_strategy = string
        fixed_size_chunking_configuration = optional(object({
          max_tokens         = number
          overlap_percentage = number
        }))
        hierarchical_chunking_configuration = optional(object({
          overlap_tokens    = number
          parent_max_tokens = number
          child_max_tokens  = number
        }))
        semantic_chunking_configuration = optional(object({
          breakpoint_percentile_threshold = number
          buffer_size                     = number
          max_token                       = number
        }))
      }))
      parsing_configuration = optional(object({
        parsing_strategy = string
        bedrock_foundation_model_configuration = optional(object({
          model_arn             = string
          parsing_modality      = optional(string)
          parsing_prompt_string = optional(string)
        }))
      }))
    }))
  }))
  default = {}

  validation {
    condition = alltrue([
      for source in var.data_sources : (source.s3_configuration != null) != (source.connector_parameters != null)
    ])
    error_message = "Each data source needs exactly one of `s3_configuration` or `connector_parameters`."
  }

  validation {
    condition = var.type == "MANAGED" || alltrue([
      for source in var.data_sources :
      source.connector_parameters == null &&
      source.sync_schedule == null &&
      source.deletion_protection_configuration == null &&
      source.media_extraction_configuration == null
    ])
    error_message = "`connector_parameters`, `sync_schedule`, `deletion_protection_configuration` and `media_extraction_configuration` only apply when `type` is `MANAGED`."
  }

  validation {
    condition = var.type == "MANAGED" || alltrue([
      for source in var.data_sources : length(try(source.s3_configuration.inclusion_prefixes, [])) <= 1
    ])
    error_message = "A data source of a `VECTOR` knowledge base accepts at most one `inclusion_prefixes` entry."
  }

  validation {
    condition     = var.type == "VECTOR" || alltrue([for source in var.data_sources : source.kms_key_arn == null])
    error_message = "A data source `kms_key_arn` only applies when `type` is `VECTOR`. The `kms_key_arn` of a `MANAGED` knowledge base also covers ingestion."
  }

  validation {
    condition = alltrue([
      for source in var.data_sources : length([
        for set in [
          try(source.sync_schedule.daily, false),
          try(source.sync_schedule.weekly, null) != null,
          try(source.sync_schedule.monthly, null) != null,
        ] : true if set
      ]) == 1 if source.sync_schedule != null
    ])
    error_message = "`sync_schedule` needs exactly one of `daily`, `weekly` or `monthly`."
  }

  validation {
    condition = alltrue([
      for source in var.data_sources :
      (source.sync_schedule.monthly.day_number != null) != source.sync_schedule.monthly.last_day_of_month
      if try(source.sync_schedule.monthly, null) != null
    ])
    error_message = "`sync_schedule.monthly` needs exactly one of `day_number` or `last_day_of_month`."
  }

  validation {
    condition = var.type != "MANAGED" || alltrue([
      for source in var.data_sources :
      contains(["FIXED_SIZE", "NONE"], source.vector_ingestion_configuration.chunking_configuration.chunking_strategy)
      if try(source.vector_ingestion_configuration.chunking_configuration, null) != null
    ])
    error_message = "A `MANAGED` knowledge base only supports the `FIXED_SIZE` and `NONE` chunking strategies."
  }

  validation {
    condition = alltrue([
      for source in var.data_sources :
      contains(
        var.type == "MANAGED" ? ["SMART_PARSING"] : ["BEDROCK_FOUNDATION_MODEL"],
        source.vector_ingestion_configuration.parsing_configuration.parsing_strategy,
      )
      if try(source.vector_ingestion_configuration.parsing_configuration, null) != null
    ])
    error_message = "`parsing_strategy` must be `SMART_PARSING` for a `MANAGED` knowledge base, and `BEDROCK_FOUNDATION_MODEL` for a `VECTOR` knowledge base."
  }
}

################################################################################
# IAM Role
################################################################################

variable "create_iam_role" {
  description = "Determines whether the IAM role that Bedrock assumes is created"
  type        = bool
  default     = true
}

variable "iam_role_arn" {
  description = "ARN of an existing IAM role for the knowledge base. Required when `create_iam_role` is `false`"
  type        = string
  default     = null

  validation {
    condition     = !var.create || var.create_iam_role || var.iam_role_arn != null
    error_message = "`iam_role_arn` is required when `create_iam_role` is `false`."
  }
}

variable "iam_role_name" {
  description = "Name to use on the IAM role"
  type        = string
  default     = "bedrock-knowledge-base"
}

variable "iam_role_use_name_prefix" {
  description = "Determines whether the IAM role name (`iam_role_name`) is used as a prefix"
  type        = bool
  default     = true
}

variable "iam_role_path" {
  description = "Path of the IAM role"
  type        = string
  default     = null
}

variable "iam_role_description" {
  description = "Description of the IAM role"
  type        = string
  default     = "Allows an Amazon Bedrock knowledge base to read its data sources and use its vector store"
}

variable "iam_role_permissions_boundary" {
  description = "ARN of the policy that is used to set the permissions boundary for the IAM role"
  type        = string
  default     = null
}

variable "iam_role_tags" {
  description = "A map of additional tags to add to the IAM role"
  type        = map(string)
  default     = {}
}

variable "iam_role_model_arns" {
  description = "ARNs of more models that the IAM role can invoke. When the embedding or parsing model is an inference profile, add the foundation model ARN of each Region that it routes to (see the `model_arns` output of the `inference-profile` module)"
  type        = list(string)
  default     = []
}

variable "iam_role_source_kms_key_arns" {
  description = "ARNs of the KMS keys that encrypt the S3 data source buckets. The IAM role can use them only through S3"
  type        = list(string)
  default     = []
}

variable "source_iam_role_policy_documents" {
  description = "List of IAM policy documents merged into the IAM role policy. Use it for the permissions of `connector_parameters` data sources, for example to read a secret, or to use a KMS key that encrypts the vector store. Statements must have unique `sid`s"
  type        = list(string)
  default     = []
}
