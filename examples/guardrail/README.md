# Guardrail

Configuration in this directory creates Amazon Bedrock guardrails with the
[guardrail](../../modules/guardrail) module:

- A classic-tier guardrail with every policy type and a published version. It is shared
  through a resource policy when you set `shared_account_ids`.
- A `STANDARD` tier guardrail with a cross-Region guardrail profile. Set
  `enforce_guardrail_account_wide` to apply it to every model invocation in the account and
  Region.
- A guardrail kept on its `DRAFT`, for iteration.
- A disabled module, which creates nothing.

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
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.73 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_guardrail"></a> [guardrail](#module\_guardrail) | ../../modules/guardrail | n/a |
| <a name="module_guardrail_cross_region"></a> [guardrail\_cross\_region](#module\_guardrail\_cross\_region) | ../../modules/guardrail | n/a |
| <a name="module_guardrail_disabled"></a> [guardrail\_disabled](#module\_guardrail\_disabled) | ../../modules/guardrail | n/a |
| <a name="module_guardrail_draft"></a> [guardrail\_draft](#module\_guardrail\_draft) | ../../modules/guardrail | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_enforce_guardrail_account_wide"></a> [enforce\_guardrail\_account\_wide](#input\_enforce\_guardrail\_account\_wide) | Whether to enforce the STANDARD tier guardrail on every model invocation in the account and Region | `bool` | `false` | no |
| <a name="input_guardrail_profile_id"></a> [guardrail\_profile\_id](#input\_guardrail\_profile\_id) | Guardrail profile for the STANDARD tier guardrail. Use the profile for your Region's geography, for example `us.guardrail.v1:0` or `eu.guardrail.v1:0` | `string` | `"us.guardrail.v1:0"` | no |
| <a name="input_region"></a> [region](#input\_region) | Region to deploy into. Defaults to the Region set in the provider configuration | `string` | `null` | no |
| <a name="input_shared_account_ids"></a> [shared\_account\_ids](#input\_shared\_account\_ids) | AWS account IDs to share the guardrail with through a resource policy | `list(string)` | `[]` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_cross_region_guardrail_identifier"></a> [cross\_region\_guardrail\_identifier](#output\_cross\_region\_guardrail\_identifier) | STANDARD tier guardrail ARN qualified with its published version |
| <a name="output_cross_region_guardrail_profile_arn"></a> [cross\_region\_guardrail\_profile\_arn](#output\_cross\_region\_guardrail\_profile\_arn) | ARN of the guardrail profile the STANDARD tier guardrail uses |
| <a name="output_draft_guardrail_id"></a> [draft\_guardrail\_id](#output\_draft\_guardrail\_id) | ID of the DRAFT-only guardrail |
| <a name="output_enforced_configuration_id"></a> [enforced\_configuration\_id](#output\_enforced\_configuration\_id) | ID of the account-level enforced guardrail configuration |
| <a name="output_guardrail_arn"></a> [guardrail\_arn](#output\_guardrail\_arn) | ARN of the guardrail |
| <a name="output_guardrail_identifier"></a> [guardrail\_identifier](#output\_guardrail\_identifier) | Guardrail ARN qualified with its published version |
| <a name="output_resource_policy"></a> [resource\_policy](#output\_resource\_policy) | Resource policy of the guardrail, when it is shared |
<!-- END_TF_DOCS -->
