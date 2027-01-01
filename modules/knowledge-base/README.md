# Amazon Bedrock Knowledge Base

Creates a knowledge base, its data sources and the IAM role that Bedrock assumes. Use the
vector store that Bedrock manages, or bring your own.

## Usage

### Managed Vector Store

Bedrock runs the vector store and the embedding model. The data source syncs each week:

```hcl
module "knowledge_base" {
  source  = "hansohn/bedrock/aws//modules/knowledge-base"
  version = "~> 0.3.0"

  name = "docs"

  data_sources = {
    documents = {
      s3_configuration = { bucket_name = "my-documents" }
      sync_schedule    = { weekly = { day_of_week = "SUNDAY" } }
    }
  }
}
```

### S3 Vectors

Use an S3 Vectors index that you own. The dimensions must match the index:

```hcl
module "knowledge_base" {
  source  = "hansohn/bedrock/aws//modules/knowledge-base"
  version = "~> 0.3.0"

  name = "docs"
  type = "VECTOR"

  embedding_model_arn           = "arn:aws:bedrock:us-east-1::foundation-model/amazon.titan-embed-text-v2:0"
  embedding_model_configuration = { dimensions = 1024 }

  storage_configuration = {
    s3_vectors_configuration = { index_arn = module.vectors.index_arns["documents"] }
  }

  data_sources = {
    documents = {
      s3_configuration = { bucket_name = "my-documents" }
    }
  }
}
```

### OpenSearch Serverless

The module does not create the collection, its policies or the vector index. Create them in
this order:

1. Create the encryption and network policies. If the collection is private, add
   `bedrock.amazonaws.com` to `SourceServices` in the network policy.
2. Create a collection of type `VECTORSEARCH`.
3. Create the vector index. The AWS provider has no resource for it. Use
   `awscc_opensearchserverless_collection_index` or the AWS console.
   - Set the engine to `faiss`, and use the field names from `field_mapping`. The dimensions
     must match the embedding model.
   - The identity that creates the index needs a data access policy and the IAM permission
     `aoss:APIAccessAll`.
   - If Terraform creates the index, refer to that resource in `vector_index_name`. Terraform
     then creates the index before the knowledge base.
4. Create the knowledge base, and a data access policy for its role:

```hcl
module "knowledge_base" {
  source  = "hansohn/bedrock/aws//modules/knowledge-base"
  version = "~> 0.3.0"

  name = "docs"
  type = "VECTOR"

  embedding_model_arn           = "arn:aws:bedrock:us-east-1::foundation-model/amazon.titan-embed-text-v2:0"
  embedding_model_configuration = { dimensions = 1024 }

  storage_configuration = {
    opensearch_serverless_configuration = {
      collection_arn    = aws_opensearchserverless_collection.docs.arn
      vector_index_name = "docs"
    }
  }
}

resource "aws_opensearchserverless_access_policy" "knowledge_base" {
  name = "docs-knowledge-base"
  type = "data"

  policy = jsonencode([{
    Principal = [module.knowledge_base.iam_role_arn]
    Rules = [
      {
        ResourceType = "collection"
        Resource     = ["collection/docs"]
        Permission   = ["aoss:DescribeCollectionItems"]
      },
      {
        ResourceType = "index"
        Resource     = ["index/docs/*"]
        Permission   = ["aoss:DescribeIndex", "aoss:ReadDocument", "aoss:WriteDocument", "aoss:UpdateIndex"]
      },
    ]
  }])
}
```

Terraform creates the access policy and the knowledge base at the same time. The AWS provider
retries for 2 minutes while the policy takes effect. If the apply fails with "storage
configuration provided is invalid", run it again. If it fails again, check the index name,
dimensions, engine, field names and network policy. The error is the same for all of them.

`terraform destroy` can delete the access policy before the data sources. Bedrock then cannot
delete the vectors, and the destroy can fail. To prevent this, use your own role, or set
`data_deletion_policy = "RETAIN"` on each data source.

With your own role, Terraform creates the access policy first and deletes it last:

- Set `create_iam_role = false` and `iam_role_arn`.
- Set `Principal` in the access policy to the ARN of your role. The module output causes a
  dependency cycle.
- Add the access policy and the IAM policy of the role to `depends_on` of the module.
- The module adds no permissions to your role. The role must trust `bedrock.amazonaws.com`. It
  must allow `bedrock:InvokeModel` on the embedding model, `aoss:APIAccessAll` on the
  collection, and read access to the data sources.

### Other Vector Stores

`storage_configuration` also accepts `opensearch_managed_cluster_configuration` and
`rds_configuration` (Aurora PostgreSQL).

See [examples/knowledge-base-managed](../../examples/knowledge-base-managed) and
[examples/knowledge-base-s3-vectors](../../examples/knowledge-base-s3-vectors).

### Other Connectors

A managed knowledge base has more connectors, such as SharePoint and Confluence. Pass their
[parameters](https://docs.aws.amazon.com/bedrock/latest/userguide/kb-managed-connect-ds.html)
as JSON, and give the role the permissions that they need:

```hcl
data_sources = {
  wiki = { connector_parameters = jsonencode({ type = "CONFLUENCE", version = "1" /* ... */ }) }
}

source_iam_role_policy_documents = [data.aws_iam_policy_document.read_secret.json]
```

## Notes

- **Terraform does not load documents.** For a managed knowledge base, set `sync_schedule`.
  Otherwise, or to sync now, run `aws bedrock-agent start-ingestion-job` with the
  `knowledge_base_id` and `data_source_ids` outputs.
- **Some changes replace the knowledge base.** These are `type`, `kms_key_arn`, the embedding
  model and `storage_configuration`. The new knowledge base is empty until you sync it. A
  change to `vector_ingestion_configuration` replaces the data source.
- **Managed knowledge base limits.** Chunking is `FIXED_SIZE` or `NONE`. A custom embedding
  model must use 1024 dimensions and `FLOAT32`. AWS supports this type in
  [some Regions](https://docs.aws.amazon.com/bedrock/latest/userguide/kb-managed-regions.html) only.
- **S3 Vectors limits.** Search is semantic only, not hybrid. Each vector can have 1 KB of
  custom metadata. Set `AMAZON_BEDROCK_TEXT` and `AMAZON_BEDROCK_METADATA` as non-filterable
  metadata keys when you create the index.
- **OpenSearch and Aurora.** The module does not create the vector index or table. Create
  them first. An OpenSearch domain also needs an access policy that includes the
  `iam_role_arn` output.
- **Customer managed keys.**
  - `kms_key_arn` encrypts a managed knowledge base. Bedrock uses the permissions of the
    identity that runs Terraform. Add the `kms_key_statements` output to the key policy.
  - `iam_role_source_kms_key_arns` lets the role read encrypted S3 documents.
  - For a key that encrypts the vector store or the database secret, allow `kms:Decrypt` with
    `source_iam_role_policy_documents`.
- **Inference profiles.** If a model ARN is an inference profile, set `iam_role_model_arns` to
  the foundation model ARNs that it routes to.
- **Slow operations.** Bedrock can take 15 minutes or more to create a managed knowledge
  base. It can take 10 minutes or more to delete a managed data source, also when the data
  source is replaced. Use credentials that stay valid for that time.
- **Connector defaults.** Bedrock can add defaults to `connector_parameters`. If a plan shows
  a change that you did not make, add those keys to your JSON.
- **Cross-account buckets.** Set `bucket_owner_account_id`. The bucket policy in the other
  account must also allow the role.
- **Not supported.** Amazon Kendra knowledge bases, vector stores that are not listed above,
  multimodal embeddings and storage, Bedrock Data Automation parsing, context enrichment and
  Lambda transformations. SQL (Amazon Redshift) knowledge bases are planned.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.69 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.69 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_bedrockagent_data_source.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrockagent_data_source) | resource |
| [aws_bedrockagent_knowledge_base.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrockagent_knowledge_base) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_create"></a> [create](#input\_create) | Determines whether resources will be created (affects all resources) | `bool` | `true` | no |
| <a name="input_create_iam_role"></a> [create\_iam\_role](#input\_create\_iam\_role) | Determines whether the IAM role that Bedrock assumes is created | `bool` | `true` | no |
| <a name="input_data_sources"></a> [data\_sources](#input\_data\_sources) | Map of data sources to create. The key is the default name. Set `s3_configuration`, or `connector_parameters` (JSON) for any other connector of a `MANAGED` knowledge base. `sync_schedule`, `deletion_protection_configuration` and `media_extraction_configuration` only apply to `MANAGED`. `kms_key_arn` encrypts transient ingestion data and only applies to `VECTOR`. Image extraction is `ENABLED` by default for `MANAGED`, as in Bedrock. A `VECTOR` data source accepts one `inclusion_prefixes` entry. Terraform does not start an ingestion job. Changing `name` or `vector_ingestion_configuration` forces a new data source | <pre>map(object({<br/>    name                 = optional(string)<br/>    description          = optional(string)<br/>    data_deletion_policy = optional(string)<br/>    kms_key_arn          = optional(string)<br/>    s3_configuration = optional(object({<br/>      bucket_name             = string<br/>      bucket_owner_account_id = optional(string)<br/>      inclusion_prefixes      = optional(list(string), [])<br/>    }))<br/>    connector_parameters = optional(string)<br/>    sync_schedule = optional(object({<br/>      daily = optional(bool, false)<br/>      weekly = optional(object({<br/>        day_of_week = string<br/>      }))<br/>      monthly = optional(object({<br/>        day_number        = optional(number)<br/>        last_day_of_month = optional(bool, false)<br/>      }))<br/>    }))<br/>    deletion_protection_configuration = optional(object({<br/>      deletion_protection_status    = string<br/>      deletion_protection_threshold = optional(number)<br/>    }))<br/>    media_extraction_configuration = optional(object({<br/>      audio_extraction_status = optional(string)<br/>      image_extraction_status = optional(string)<br/>      video_extraction_status = optional(string)<br/>    }))<br/>    vector_ingestion_configuration = optional(object({<br/>      chunking_configuration = optional(object({<br/>        chunking_strategy = string<br/>        fixed_size_chunking_configuration = optional(object({<br/>          max_tokens         = number<br/>          overlap_percentage = number<br/>        }))<br/>        hierarchical_chunking_configuration = optional(object({<br/>          overlap_tokens    = number<br/>          parent_max_tokens = number<br/>          child_max_tokens  = number<br/>        }))<br/>        semantic_chunking_configuration = optional(object({<br/>          breakpoint_percentile_threshold = number<br/>          buffer_size                     = number<br/>          max_token                       = number<br/>        }))<br/>      }))<br/>      parsing_configuration = optional(object({<br/>        parsing_strategy = string<br/>        bedrock_foundation_model_configuration = optional(object({<br/>          model_arn             = string<br/>          parsing_modality      = optional(string)<br/>          parsing_prompt_string = optional(string)<br/>        }))<br/>      }))<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_description"></a> [description](#input\_description) | Description of the knowledge base | `string` | `null` | no |
| <a name="input_embedding_model_arn"></a> [embedding\_model\_arn](#input\_embedding\_model\_arn) | ARN of the embedding model. Required when `type` is `VECTOR`. A `MANAGED` knowledge base uses an embedding model that Bedrock manages when this is not set. If the ARN comes from a resource in the same apply, a `MANAGED` knowledge base also needs a data source or `iam_role_model_arns`. Changing this forces a new knowledge base | `string` | `null` | no |
| <a name="input_embedding_model_configuration"></a> [embedding\_model\_configuration](#input\_embedding\_model\_configuration) | Vector settings of `embedding_model_arn`. `dimensions` must match the vector index. A `MANAGED` knowledge base only supports 1024 dimensions and `FLOAT32`, which are the defaults for that type. Changing this forces a new knowledge base | <pre>object({<br/>    dimensions          = optional(number)<br/>    embedding_data_type = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_iam_role_arn"></a> [iam\_role\_arn](#input\_iam\_role\_arn) | ARN of an existing IAM role for the knowledge base. Required when `create_iam_role` is `false` | `string` | `null` | no |
| <a name="input_iam_role_description"></a> [iam\_role\_description](#input\_iam\_role\_description) | Description of the IAM role | `string` | `"Allows an Amazon Bedrock knowledge base to read its data sources and use its vector store"` | no |
| <a name="input_iam_role_model_arns"></a> [iam\_role\_model\_arns](#input\_iam\_role\_model\_arns) | ARNs of more models that the IAM role can invoke. When the embedding or parsing model is an inference profile, add the foundation model ARN of each Region that it routes to (see the `model_arns` output of the `inference-profile` module) | `list(string)` | `[]` | no |
| <a name="input_iam_role_name"></a> [iam\_role\_name](#input\_iam\_role\_name) | Name to use on the IAM role | `string` | `"bedrock-knowledge-base"` | no |
| <a name="input_iam_role_path"></a> [iam\_role\_path](#input\_iam\_role\_path) | Path of the IAM role | `string` | `null` | no |
| <a name="input_iam_role_permissions_boundary"></a> [iam\_role\_permissions\_boundary](#input\_iam\_role\_permissions\_boundary) | ARN of the policy that is used to set the permissions boundary for the IAM role | `string` | `null` | no |
| <a name="input_iam_role_source_kms_key_arns"></a> [iam\_role\_source\_kms\_key\_arns](#input\_iam\_role\_source\_kms\_key\_arns) | ARNs of the KMS keys that encrypt the S3 data source buckets. The IAM role can use them only through S3 | `list(string)` | `[]` | no |
| <a name="input_iam_role_tags"></a> [iam\_role\_tags](#input\_iam\_role\_tags) | A map of additional tags to add to the IAM role | `map(string)` | `{}` | no |
| <a name="input_iam_role_use_name_prefix"></a> [iam\_role\_use\_name\_prefix](#input\_iam\_role\_use\_name\_prefix) | Determines whether the IAM role name (`iam_role_name`) is used as a prefix | `bool` | `true` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | ARN of the KMS key used to encrypt a `MANAGED` knowledge base. The identity that runs Terraform must be able to use the key (see the `kms_key_statements` output). Changing this forces a new knowledge base | `string` | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the knowledge base | `string` | `""` | no |
| <a name="input_region"></a> [region](#input\_region) | Region where the resource(s) will be managed. Defaults to the Region set in the provider configuration | `string` | `null` | no |
| <a name="input_source_iam_role_policy_documents"></a> [source\_iam\_role\_policy\_documents](#input\_source\_iam\_role\_policy\_documents) | List of IAM policy documents merged into the IAM role policy. Use it for the permissions of `connector_parameters` data sources, for example to read a secret, or to use a KMS key that encrypts the vector store. Statements must have unique `sid`s | `list(string)` | `[]` | no |
| <a name="input_storage_configuration"></a> [storage\_configuration](#input\_storage\_configuration) | Existing vector store of a `VECTOR` knowledge base. Set exactly one block. The field mapping defaults are the names that the AWS documentation uses. Changing this forces a new knowledge base | <pre>object({<br/>    s3_vectors_configuration = optional(object({<br/>      index_arn = string<br/>    }))<br/>    opensearch_serverless_configuration = optional(object({<br/>      collection_arn    = string<br/>      vector_index_name = string<br/>      field_mapping = optional(object({<br/>        metadata_field = optional(string, "AMAZON_BEDROCK_METADATA")<br/>        text_field     = optional(string, "AMAZON_BEDROCK_TEXT_CHUNK")<br/>        vector_field   = optional(string, "bedrock-knowledge-base-default-vector")<br/>      }), {})<br/>    }))<br/>    opensearch_managed_cluster_configuration = optional(object({<br/>      domain_arn        = string<br/>      domain_endpoint   = string<br/>      vector_index_name = string<br/>      field_mapping = optional(object({<br/>        metadata_field = optional(string, "AMAZON_BEDROCK_METADATA")<br/>        text_field     = optional(string, "AMAZON_BEDROCK_TEXT_CHUNK")<br/>        vector_field   = optional(string, "bedrock-knowledge-base-default-vector")<br/>      }), {})<br/>    }))<br/>    rds_configuration = optional(object({<br/>      resource_arn           = string<br/>      credentials_secret_arn = string<br/>      database_name          = string<br/>      table_name             = string<br/>      field_mapping = optional(object({<br/>        primary_key_field     = optional(string, "id")<br/>        vector_field          = optional(string, "embedding")<br/>        text_field            = optional(string, "chunks")<br/>        metadata_field        = optional(string, "metadata")<br/>        custom_metadata_field = optional(string)<br/>      }), {})<br/>    }))<br/>  })</pre> | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | A map of tags to add to all resources | `map(string)` | `{}` | no |
| <a name="input_type"></a> [type](#input\_type) | Type of knowledge base. `MANAGED` uses a vector store that Bedrock runs. `VECTOR` uses the vector store in `storage_configuration`. Changing this forces a new knowledge base | `string` | `"MANAGED"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_data_source_ids"></a> [data\_source\_ids](#output\_data\_source\_ids) | Map of data source keys to data source IDs |
| <a name="output_iam_role_arn"></a> [iam\_role\_arn](#output\_iam\_role\_arn) | ARN of the IAM role that Bedrock assumes |
| <a name="output_iam_role_name"></a> [iam\_role\_name](#output\_iam\_role\_name) | Name of the IAM role that Bedrock assumes |
| <a name="output_iam_role_unique_id"></a> [iam\_role\_unique\_id](#output\_iam\_role\_unique\_id) | Stable and unique string identifying the IAM role |
| <a name="output_kms_key_statements"></a> [kms\_key\_statements](#output\_kms\_key\_statements) | KMS key policy statements that let identities in this account create a `MANAGED` knowledge base with a customer managed key, in the shape the `terraform-aws-modules/kms` module's `key_statements` input takes. The identity that runs Terraform also needs these permissions in its IAM policy |
| <a name="output_knowledge_base_arn"></a> [knowledge\_base\_arn](#output\_knowledge\_base\_arn) | ARN of the knowledge base |
| <a name="output_knowledge_base_id"></a> [knowledge\_base\_id](#output\_knowledge\_base\_id) | ID of the knowledge base. Use it to retrieve data and to start an ingestion job |
<!-- END_TF_DOCS -->
