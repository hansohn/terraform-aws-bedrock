# Knowledge Base With S3 Vectors

Configuration in this directory creates a knowledge base with the
[knowledge-base](../../modules/knowledge-base) module:

- An S3 Vectors bucket and index that you own.
- An embedding model that you choose with `embedding_model_id`.
- An S3 bucket for documents, split into chunks of 300 tokens.

## Usage

```bash
terraform init
terraform plan
terraform apply
```

Upload a document and start a sync:

```bash
aws s3 cp my-document.pdf "s3://$(terraform output -raw documents_bucket_name)/"
aws bedrock-agent start-ingestion-job \
  --knowledge-base-id "$(terraform output -raw knowledge_base_id)" \
  --data-source-id "$(terraform output -raw data_source_id)"
```

When the job is complete, search the documents:

```bash
aws bedrock-agent-runtime retrieve \
  --knowledge-base-id "$(terraform output -raw knowledge_base_id)" \
  --retrieval-query '{"text":"What is this document about?"}'
```

Run `terraform destroy` when you are done. This also deletes the documents.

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

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_documents_bucket"></a> [documents\_bucket](#module\_documents\_bucket) | terraform-aws-modules/s3-bucket/aws | ~> 5.18 |
| <a name="module_knowledge_base"></a> [knowledge\_base](#module\_knowledge\_base) | ../../modules/knowledge-base | n/a |
| <a name="module_vectors"></a> [vectors](#module\_vectors) | terraform-aws-modules/s3-bucket/aws//modules/vectors | ~> 5.18 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_embedding_dimensions"></a> [embedding\_dimensions](#input\_embedding\_dimensions) | Number of dimensions of the vectors and the index | `number` | `1024` | no |
| <a name="input_embedding_model_id"></a> [embedding\_model\_id](#input\_embedding\_model\_id) | ID of the embedding model. It must support `embedding_dimensions` | `string` | `"amazon.titan-embed-text-v2:0"` | no |
| <a name="input_region"></a> [region](#input\_region) | Region to deploy into. Defaults to the Region set in the provider configuration | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_data_source_id"></a> [data\_source\_id](#output\_data\_source\_id) | ID of the documents data source. Use it to start an ingestion job |
| <a name="output_documents_bucket_name"></a> [documents\_bucket\_name](#output\_documents\_bucket\_name) | Name of the S3 bucket to upload documents to |
| <a name="output_knowledge_base_id"></a> [knowledge\_base\_id](#output\_knowledge\_base\_id) | ID of the knowledge base |
<!-- END_TF_DOCS -->
