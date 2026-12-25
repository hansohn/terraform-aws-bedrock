# Secure Baseline

An account baseline for production Amazon Bedrock use:

- **KMS:** two customer managed keys, from
  [terraform-aws-modules/kms](https://github.com/terraform-aws-modules/terraform-aws-kms).
  One encrypts invocation logs. The other encrypts the guardrail. The keys are separate,
  so the consumer policy does not grant `kms:Decrypt` on the logs.
- **Invocation logging:** logs go to an S3 bucket from
  [terraform-aws-modules/s3-bucket](https://github.com/terraform-aws-modules/terraform-aws-s3-bucket)
  (SSE-KMS, TLS only, lifecycle expiry) and to a KMS-encrypted CloudWatch log group.
  Bodies over 100 KB go to the same bucket.
- **Guardrail:** `STANDARD` tier content and topic filters, PII blocking and masking,
  profanity filtering and contextual grounding. A version is published on every change
  except tag-only changes, and old versions are kept. Set
  `enforce_guardrail_account_wide` to apply it to every model invocation in the account
  and Region.
- **Inference profile:** an application profile tagged for cost allocation, with a consumer
  IAM policy. The policy only allows invocations through the profile that apply the
  published guardrail.
- **VPC endpoints:** optional interface endpoints for the Bedrock control plane, runtime
  and agent APIs, from
  [terraform-aws-modules/vpc](https://github.com/terraform-aws-modules/terraform-aws-vpc)
  `vpc-endpoints`.

> [!NOTE]
> Invocation logging and guardrail enforcement are configured once per account and
> Region. Applying this example replaces any existing configuration in that Region.

## Usage

```bash
terraform init
terraform plan -var 'inference_profile_id=<system-defined-profile-id>'
terraform apply -var 'inference_profile_id=<system-defined-profile-id>'
```

To create the VPC endpoints, also set `vpc_id`, `private_subnet_ids` and
`vpc_cidr_blocks`. Attach the `consumer_policy_arn` output to the roles that call Bedrock.

### Verify

`verify.sh` checks the applied example against the Bedrock API. Use it in a sandbox
account, with administrator credentials. It needs the AWS CLI and `jq`:

```bash
./verify.sh <expected-account-id>
```

The script creates a temporary role that has only the consumer policy. It checks that:

- The role can call the model only through the profile with the published guardrail.
- The guardrail blocks a denied topic.
- The invocation log reaches CloudWatch Logs and S3.

The script deletes the role when it exits. Model calls and guardrail evaluations are
charged.

### Clean up

Run `terraform destroy` when you are done. The S3 bucket must be emptied first.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.73 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.73 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_guardrail"></a> [guardrail](#module\_guardrail) | ../../modules/guardrail | n/a |
| <a name="module_guardrail_kms"></a> [guardrail\_kms](#module\_guardrail\_kms) | terraform-aws-modules/kms/aws | ~> 4.2 |
| <a name="module_inference_profile"></a> [inference\_profile](#module\_inference\_profile) | ../../modules/inference-profile | n/a |
| <a name="module_invocation_logging"></a> [invocation\_logging](#module\_invocation\_logging) | ../../modules/invocation-logging | n/a |
| <a name="module_kms"></a> [kms](#module\_kms) | terraform-aws-modules/kms/aws | ~> 4.2 |
| <a name="module_log_bucket"></a> [log\_bucket](#module\_log\_bucket) | terraform-aws-modules/s3-bucket/aws | ~> 5.18 |
| <a name="module_vpc_endpoints"></a> [vpc\_endpoints](#module\_vpc\_endpoints) | terraform-aws-modules/vpc/aws//modules/vpc-endpoints | ~> 6.9 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_cost_center"></a> [cost\_center](#input\_cost\_center) | Cost center tag on the inference profile, for cost allocation | `string` | `"platform"` | no |
| <a name="input_enforce_guardrail_account_wide"></a> [enforce\_guardrail\_account\_wide](#input\_enforce\_guardrail\_account\_wide) | Whether to enforce the guardrail on every model invocation in the account and Region, not only on callers using the consumer policy | `bool` | `false` | no |
| <a name="input_guardrail_profile_id"></a> [guardrail\_profile\_id](#input\_guardrail\_profile\_id) | Guardrail profile for cross-Region guardrail evaluation, which the `STANDARD` tier requires. Use the profile for your Region's geography, for example `us.guardrail.v1:0` or `eu.guardrail.v1:0` | `string` | `"us.guardrail.v1:0"` | no |
| <a name="input_inference_profile_id"></a> [inference\_profile\_id](#input\_inference\_profile\_id) | ID of a system-defined inference profile to build the application profile from. List the profiles available in your Region with `aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED` | `string` | n/a | yes |
| <a name="input_log_retention_in_days"></a> [log\_retention\_in\_days](#input\_log\_retention\_in\_days) | Days to keep invocation logs in S3 and CloudWatch Logs | `number` | `365` | no |
| <a name="input_private_subnet_ids"></a> [private\_subnet\_ids](#input\_private\_subnet\_ids) | Subnets for the Bedrock interface endpoints | `list(string)` | `[]` | no |
| <a name="input_region"></a> [region](#input\_region) | Region to deploy into. Defaults to the Region set in the provider configuration | `string` | `null` | no |
| <a name="input_vpc_cidr_blocks"></a> [vpc\_cidr\_blocks](#input\_vpc\_cidr\_blocks) | CIDR blocks allowed to reach the Bedrock interface endpoints over HTTPS | `list(string)` | `[]` | no |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | ID of the VPC to create Bedrock interface endpoints in. No endpoints are created when `null` | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_consumer_policy_arn"></a> [consumer\_policy\_arn](#output\_consumer\_policy\_arn) | IAM policy to attach to callers. It only allows invocations through the inference profile that apply the guardrail |
| <a name="output_guardrail_arn"></a> [guardrail\_arn](#output\_guardrail\_arn) | ARN of the guardrail |
| <a name="output_guardrail_identifier"></a> [guardrail\_identifier](#output\_guardrail\_identifier) | Guardrail ARN qualified with its published version |
| <a name="output_guardrail_kms_key_arn"></a> [guardrail\_kms\_key\_arn](#output\_guardrail\_kms\_key\_arn) | ARN of the KMS key encrypting the guardrail |
| <a name="output_inference_profile_arn"></a> [inference\_profile\_arn](#output\_inference\_profile\_arn) | ARN of the application inference profile. Use it as the model ID |
| <a name="output_invocation_log_bucket"></a> [invocation\_log\_bucket](#output\_invocation\_log\_bucket) | S3 bucket receiving model invocation logs |
| <a name="output_invocation_log_group_name"></a> [invocation\_log\_group\_name](#output\_invocation\_log\_group\_name) | CloudWatch log group receiving model invocation logs |
| <a name="output_kms_key_arn"></a> [kms\_key\_arn](#output\_kms\_key\_arn) | ARN of the KMS key encrypting invocation logs |
| <a name="output_vpc_endpoints"></a> [vpc\_endpoints](#output\_vpc\_endpoints) | Bedrock interface endpoints, keyed by service |
<!-- END_TF_DOCS -->
