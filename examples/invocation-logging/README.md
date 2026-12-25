# Invocation Logging

Configuration in this directory configures Amazon Bedrock model invocation logging with
the [invocation-logging](../../modules/invocation-logging) module:

- Delivery to an S3 bucket, with the bucket policy attached by the module before logging
  is enabled.
- Delivery to a CloudWatch log group in the `INFREQUENT_ACCESS` class, with payloads over
  100 KB written to the same bucket.
- Text only: image, embedding and video data are not logged.
- A disabled module, which creates nothing.

The bucket uses `force_destroy`, so `terraform destroy` also deletes the logs. For
customer managed keys, see [secure-baseline](../secure-baseline).

> [!NOTE]
> Invocation logging is configured once per account and Region. Applying this example
> replaces any existing invocation logging configuration in that Region.

## Usage

```bash
terraform init
terraform plan
terraform apply
```

Run `terraform destroy` when you are done.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.44 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.44 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_invocation_logging"></a> [invocation\_logging](#module\_invocation\_logging) | ../../modules/invocation-logging | n/a |
| <a name="module_invocation_logging_disabled"></a> [invocation\_logging\_disabled](#module\_invocation\_logging\_disabled) | ../../modules/invocation-logging | n/a |
| <a name="module_log_bucket"></a> [log\_bucket](#module\_log\_bucket) | terraform-aws-modules/s3-bucket/aws | ~> 5.18 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_region"></a> [region](#input\_region) | Region to deploy into. Defaults to the Region set in the provider configuration | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_cloudwatch_log_group_name"></a> [cloudwatch\_log\_group\_name](#output\_cloudwatch\_log\_group\_name) | CloudWatch log group receiving invocation logs |
| <a name="output_iam_role_arn"></a> [iam\_role\_arn](#output\_iam\_role\_arn) | ARN of the role Bedrock assumes to write to CloudWatch Logs |
| <a name="output_region"></a> [region](#output\_region) | Region the invocation logging configuration applies to |
| <a name="output_s3_bucket_policy"></a> [s3\_bucket\_policy](#output\_s3\_bucket\_policy) | Bucket policy attached to the log bucket |
<!-- END_TF_DOCS -->
