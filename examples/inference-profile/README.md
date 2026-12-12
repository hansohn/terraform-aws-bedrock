# Inference Profile

Configuration in this directory creates Amazon Bedrock application inference profiles with
the [inference-profile](../../modules/inference-profile) module:

- A cross-Region profile copied from a system-defined profile, with cost allocation tags
  and a consumer IAM policy.
- A profile whose consumer policy only allows invocations that apply a published
  guardrail.
- A single-Region profile from a foundation model ARN, when you set
  `foundation_model_arn`.
- A disabled module, which creates nothing.

## Usage

```bash
terraform init
terraform plan -var 'inference_profile_id=<system-defined-profile-id>'
terraform apply -var 'inference_profile_id=<system-defined-profile-id>'
```

List the system-defined profiles in your Region with
`aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED`.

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
| <a name="module_inference_profile_disabled"></a> [inference\_profile\_disabled](#module\_inference\_profile\_disabled) | ../../modules/inference-profile | n/a |
| <a name="module_inference_profile_guarded"></a> [inference\_profile\_guarded](#module\_inference\_profile\_guarded) | ../../modules/inference-profile | n/a |
| <a name="module_inference_profile_single_region"></a> [inference\_profile\_single\_region](#module\_inference\_profile\_single\_region) | ../../modules/inference-profile | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_foundation_model_arn"></a> [foundation\_model\_arn](#input\_foundation\_model\_arn) | Foundation model ARN for a single-Region profile, for example `arn:aws:bedrock:us-east-1::foundation-model/<model-id>`. No single-Region profile is created when `null` | `string` | `null` | no |
| <a name="input_inference_profile_id"></a> [inference\_profile\_id](#input\_inference\_profile\_id) | ID of a system-defined inference profile to build application profiles from. List the profiles available in your Region with `aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED` | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | Region to deploy into. Defaults to the Region set in the provider configuration | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | ARN of the cross-Region application inference profile. Use it as the model ID |
| <a name="output_consumer_policy_arn"></a> [consumer\_policy\_arn](#output\_consumer\_policy\_arn) | ARN of the consumer IAM policy for the cross-Region profile |
| <a name="output_guarded_arn"></a> [guarded\_arn](#output\_guarded\_arn) | ARN of the application inference profile that requires the guardrail |
| <a name="output_guarded_consumer_policy_json"></a> [guarded\_consumer\_policy\_json](#output\_guarded\_consumer\_policy\_json) | Consumer policy that only allows invocations that apply the guardrail |
| <a name="output_model_arns"></a> [model\_arns](#output\_model\_arns) | Foundation model ARNs the cross-Region profile routes to |
| <a name="output_single_region_arn"></a> [single\_region\_arn](#output\_single\_region\_arn) | ARN of the single-Region application inference profile |
<!-- END_TF_DOCS -->
