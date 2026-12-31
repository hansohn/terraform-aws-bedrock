# Amazon Bedrock Model Invocation Logging

Configures model invocation logging for the account and Region, delivering prompts,
responses and metadata to Amazon S3, CloudWatch Logs, or both.

## Usage

### CloudWatch Logs

The module creates the log group and the role Bedrock assumes to write to it:

```hcl
module "invocation_logging" {
  source  = "hansohn/bedrock/aws//modules/invocation-logging"
  version = "~> 0.2.0"

  cloudwatch_config = {}

  cloudwatch_log_group_retention_in_days = 30
}
```

### Amazon S3 and CloudWatch Logs With a Customer Managed Key

The S3 bucket is yours. The module attaches the bucket policy Bedrock needs before it
enables logging, and supplies the KMS key statements for Bedrock and CloudWatch Logs:

```hcl
module "kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "~> 4.2"

  aliases        = ["bedrock/invocation-logs"]
  key_statements = module.invocation_logging.kms_key_statements
}

module "invocation_logging" {
  source  = "hansohn/bedrock/aws//modules/invocation-logging"
  version = "~> 0.2.0"

  s3_config = {
    bucket_name = module.log_bucket.s3_bucket_id
    key_prefix  = "bedrock"
  }
  attach_s3_bucket_policy           = true
  source_s3_bucket_policy_documents = [data.aws_iam_policy_document.deny_insecure_transport.json]

  cloudwatch_config               = {}
  cloudwatch_log_group_kms_key_id = module.kms.key_arn
}
```

See [examples/secure-baseline](../../examples/secure-baseline) for the bucket configuration.

## Notes

- **One configuration per account and Region.** Bedrock keeps a single invocation logging
  configuration per account and Region. Manage it from one place only.
- **Logs contain full prompts and responses.** Treat the destinations as sensitive: encrypt
  them, restrict access, and set retention to match your data policy.
- **S3 bucket requirements.** The bucket must be in the same account and Region, with ACLs
  disabled (`BucketOwnerEnforced`). Bedrock checks write access when logging is enabled,
  so the bucket policy must exist first:
  - `attach_s3_bucket_policy = true` attaches it for you, in the right order. It replaces
    any existing bucket policy, so merge your other statements in with
    `source_s3_bucket_policy_documents`.
  - Otherwise, attach the `s3_bucket_policy` output in an earlier apply. Terraform
    cannot order a policy built from this module's output before the module's own
    logging configuration.
- **Large payloads.** With CloudWatch Logs, bodies over 100 KB go to
  `cloudwatch_config.large_data_delivery_s3_config`. Use the `s3_config` bucket, or no
  `s3_config`, and `attach_s3_bucket_policy` covers it. For a separate bucket next to
  `s3_config`, attach the `large_data_s3_bucket_policy` output in an earlier apply.
- **Customer managed keys.** Add the `kms_key_statements` output to the key policy of any
  key used for the bucket (SSE-KMS) or the log group. The statements are in the shape the
  [terraform-aws-modules/kms](https://github.com/terraform-aws-modules/terraform-aws-kms)
  `key_statements` input takes.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_bedrock_model_invocation_logging_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrock_model_invocation_logging_configuration) | resource |
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_s3_bucket_policy.large_data](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_attach_s3_bucket_policy"></a> [attach\_s3\_bucket\_policy](#input\_attach\_s3\_bucket\_policy) | Determines whether the module attaches the generated bucket policy before it enables logging. It attaches `s3_bucket_policy` to `s3_config.bucket_name` (which also covers large data in the same bucket), or `large_data_s3_bucket_policy` to the large data bucket when `s3_config` is not set. This replaces any existing bucket policy, so merge other statements in with `source_s3_bucket_policy_documents`. Bedrock checks write access when logging is enabled, so a policy the module does not attach must be attached in an earlier apply | `bool` | `false` | no |
| <a name="input_cloudwatch_config"></a> [cloudwatch\_config](#input\_cloudwatch\_config) | Delivers invocation logs to CloudWatch Logs. `log_group_name` and `role_arn` are only used when the module does not create them (`create_cloudwatch_log_group`, `create_iam_role`). Bodies over 100 KB go to `large_data_delivery_s3_config` when set | <pre>object({<br/>    log_group_name = optional(string)<br/>    role_arn       = optional(string)<br/>    large_data_delivery_s3_config = optional(object({<br/>      bucket_name = string<br/>      key_prefix  = optional(string)<br/>    }))<br/>  })</pre> | `null` | no |
| <a name="input_cloudwatch_log_group_class"></a> [cloudwatch\_log\_group\_class](#input\_cloudwatch\_log\_group\_class) | Log class of the log group. Valid values are `STANDARD` and `INFREQUENT_ACCESS` | `string` | `null` | no |
| <a name="input_cloudwatch_log_group_kms_key_id"></a> [cloudwatch\_log\_group\_kms\_key\_id](#input\_cloudwatch\_log\_group\_kms\_key\_id) | ARN of the KMS key used to encrypt the log group. The key policy must allow CloudWatch Logs to use it (see the `kms_key_statements` output) | `string` | `null` | no |
| <a name="input_cloudwatch_log_group_name"></a> [cloudwatch\_log\_group\_name](#input\_cloudwatch\_log\_group\_name) | Name of the CloudWatch log group to create | `string` | `"/aws/bedrock/model-invocations"` | no |
| <a name="input_cloudwatch_log_group_retention_in_days"></a> [cloudwatch\_log\_group\_retention\_in\_days](#input\_cloudwatch\_log\_group\_retention\_in\_days) | Number of days to retain invocation logs. Logs contain full prompts and responses, so set this to match your data retention policy | `number` | `90` | no |
| <a name="input_cloudwatch_log_group_tags"></a> [cloudwatch\_log\_group\_tags](#input\_cloudwatch\_log\_group\_tags) | A map of additional tags to add to the CloudWatch log group | `map(string)` | `{}` | no |
| <a name="input_create"></a> [create](#input\_create) | Determines whether resources will be created (affects all resources) | `bool` | `true` | no |
| <a name="input_create_cloudwatch_log_group"></a> [create\_cloudwatch\_log\_group](#input\_create\_cloudwatch\_log\_group) | Determines whether a CloudWatch log group is created when `cloudwatch_config` is set | `bool` | `true` | no |
| <a name="input_create_iam_role"></a> [create\_iam\_role](#input\_create\_iam\_role) | Determines whether the IAM role Bedrock assumes to write to CloudWatch Logs is created when `cloudwatch_config` is set | `bool` | `true` | no |
| <a name="input_embedding_data_delivery_enabled"></a> [embedding\_data\_delivery\_enabled](#input\_embedding\_data\_delivery\_enabled) | Whether embeddings are logged. Defaults to `true` | `bool` | `null` | no |
| <a name="input_iam_role_description"></a> [iam\_role\_description](#input\_iam\_role\_description) | Description of the IAM role | `string` | `"Allows Amazon Bedrock to deliver model invocation logs to CloudWatch Logs"` | no |
| <a name="input_iam_role_name"></a> [iam\_role\_name](#input\_iam\_role\_name) | Name to use on the IAM role | `string` | `"bedrock-invocation-logging"` | no |
| <a name="input_iam_role_path"></a> [iam\_role\_path](#input\_iam\_role\_path) | Path of the IAM role | `string` | `null` | no |
| <a name="input_iam_role_permissions_boundary"></a> [iam\_role\_permissions\_boundary](#input\_iam\_role\_permissions\_boundary) | ARN of the policy that is used to set the permissions boundary for the IAM role | `string` | `null` | no |
| <a name="input_iam_role_tags"></a> [iam\_role\_tags](#input\_iam\_role\_tags) | A map of additional tags to add to the IAM role | `map(string)` | `{}` | no |
| <a name="input_iam_role_use_name_prefix"></a> [iam\_role\_use\_name\_prefix](#input\_iam\_role\_use\_name\_prefix) | Determines whether the IAM role name (`iam_role_name`) is used as a prefix | `bool` | `true` | no |
| <a name="input_image_data_delivery_enabled"></a> [image\_data\_delivery\_enabled](#input\_image\_data\_delivery\_enabled) | Whether image data is logged. Defaults to `true` | `bool` | `null` | no |
| <a name="input_override_s3_bucket_policy_documents"></a> [override\_s3\_bucket\_policy\_documents](#input\_override\_s3\_bucket\_policy\_documents) | List of IAM policy documents merged into every generated bucket policy. Statements with non-blank `sid`s override statements with the same `sid` | `list(string)` | `[]` | no |
| <a name="input_region"></a> [region](#input\_region) | Region where the resource(s) will be managed. Defaults to the Region set in the provider configuration | `string` | `null` | no |
| <a name="input_s3_config"></a> [s3\_config](#input\_s3\_config) | Delivers invocation logs to an existing S3 bucket in the same account and Region. The bucket must have ACLs disabled and a policy that lets Bedrock write to it (see `attach_s3_bucket_policy` and the `s3_bucket_policy` and `large_data_s3_bucket_policy` outputs) | <pre>object({<br/>    bucket_name = string<br/>    key_prefix  = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_source_s3_bucket_policy_documents"></a> [source\_s3\_bucket\_policy\_documents](#input\_source\_s3\_bucket\_policy\_documents) | List of IAM policy documents merged into every generated bucket policy, for example a TLS-only deny. Statements must have unique `sid`s | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | A map of tags to add to all resources | `map(string)` | `{}` | no |
| <a name="input_text_data_delivery_enabled"></a> [text\_data\_delivery\_enabled](#input\_text\_data\_delivery\_enabled) | Whether text prompts and responses are logged. Defaults to `true` | `bool` | `null` | no |
| <a name="input_video_data_delivery_enabled"></a> [video\_data\_delivery\_enabled](#input\_video\_data\_delivery\_enabled) | Whether video data is logged. Defaults to `true` | `bool` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_cloudwatch_log_group_arn"></a> [cloudwatch\_log\_group\_arn](#output\_cloudwatch\_log\_group\_arn) | ARN of the CloudWatch log group created by the module |
| <a name="output_cloudwatch_log_group_name"></a> [cloudwatch\_log\_group\_name](#output\_cloudwatch\_log\_group\_name) | Name of the CloudWatch log group receiving invocation logs |
| <a name="output_iam_role_arn"></a> [iam\_role\_arn](#output\_iam\_role\_arn) | ARN of the IAM role Bedrock assumes to write to CloudWatch Logs |
| <a name="output_iam_role_name"></a> [iam\_role\_name](#output\_iam\_role\_name) | Name of the IAM role Bedrock assumes to write to CloudWatch Logs |
| <a name="output_iam_role_unique_id"></a> [iam\_role\_unique\_id](#output\_iam\_role\_unique\_id) | Stable and unique string identifying the IAM role |
| <a name="output_kms_key_statements"></a> [kms\_key\_statements](#output\_kms\_key\_statements) | KMS key policy statements that let Bedrock (S3 SSE-KMS) and CloudWatch Logs (log group encryption) use a customer managed key, in the shape the `terraform-aws-modules/kms` module's `key_statements` input takes |
| <a name="output_large_data_s3_bucket_policy"></a> [large\_data\_s3\_bucket\_policy](#output\_large\_data\_s3\_bucket\_policy) | Bucket policy that lets Bedrock write large CloudWatch payloads to `cloudwatch_config.large_data_delivery_s3_config.bucket_name`. Not needed when that bucket is `s3_config.bucket_name`, because `s3_bucket_policy` already covers it. The module attaches it with `attach_s3_bucket_policy` only when `s3_config` is not set; otherwise attach it in an earlier apply |
| <a name="output_region"></a> [region](#output\_region) | Region the model invocation logging configuration applies to. The configuration is a per-account, per-Region singleton |
| <a name="output_s3_bucket_policy"></a> [s3\_bucket\_policy](#output\_s3\_bucket\_policy) | Bucket policy that lets Bedrock write invocation logs to `s3_config.bucket_name`. Set `attach_s3_bucket_policy`, or attach it in an earlier apply: Bedrock checks write access when logging is enabled |
<!-- END_TF_DOCS -->
