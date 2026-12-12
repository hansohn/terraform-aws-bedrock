# Simple

A low-cost baseline for experimenting with Amazon Bedrock in a development account:

- A guardrail with classic-tier content filters, kept on its `DRAFT` so you can iterate.
- Model invocation logging to CloudWatch Logs, kept for 7 days.
- An application inference profile for tracking your usage.

There is no KMS key, S3 bucket or VPC endpoint. See [secure-baseline](../secure-baseline) for those.

> [!NOTE]
> Invocation logging is configured once per account and Region. Applying this example
> replaces any existing invocation logging configuration in that Region.

## Usage

```bash
terraform init
terraform plan -var 'inference_profile_id=<system-defined-profile-id>'
terraform apply -var 'inference_profile_id=<system-defined-profile-id>'
```

List the system-defined profiles in your Region with
`aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED`.

Invoke a model through the profile with the guardrail:

```bash
aws bedrock-runtime converse \
  --model-id "$(terraform output -raw inference_profile_arn)" \
  --guardrail-config "guardrailIdentifier=$(terraform output -raw guardrail_id),guardrailVersion=DRAFT" \
  --messages '[{"role":"user","content":[{"text":"Hello"}]}]'
```

Run `terraform destroy` when you are done.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.73 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_guardrail"></a> [guardrail](#module\_guardrail) | ../../modules/guardrail | n/a |
| <a name="module_inference_profile"></a> [inference\_profile](#module\_inference\_profile) | ../../modules/inference-profile | n/a |
| <a name="module_invocation_logging"></a> [invocation\_logging](#module\_invocation\_logging) | ../../modules/invocation-logging | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_inference_profile_id"></a> [inference\_profile\_id](#input\_inference\_profile\_id) | ID of a system-defined inference profile to build the application profile from. List the profiles available in your Region with `aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED` | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | Region to deploy into. Defaults to the Region set in the provider configuration | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_consumer_policy_json"></a> [consumer\_policy\_json](#output\_consumer\_policy\_json) | IAM policy that lets a caller invoke models through the inference profile |
| <a name="output_guardrail_id"></a> [guardrail\_id](#output\_guardrail\_id) | ID of the guardrail. Pass it with version `DRAFT` when invoking a model |
| <a name="output_guardrail_identifier"></a> [guardrail\_identifier](#output\_guardrail\_identifier) | Guardrail identifier for the `bedrock:GuardrailIdentifier` IAM condition key |
| <a name="output_inference_profile_arn"></a> [inference\_profile\_arn](#output\_inference\_profile\_arn) | ARN of the application inference profile. Use it as the model ID |
| <a name="output_invocation_log_group_name"></a> [invocation\_log\_group\_name](#output\_invocation\_log\_group\_name) | CloudWatch log group receiving model invocation logs |
<!-- END_TF_DOCS -->
