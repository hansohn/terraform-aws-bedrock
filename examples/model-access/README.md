# Model Access

Configuration in this directory manages Amazon Bedrock model access with the
[model-access](../../modules/model-access) module:

- AWS Marketplace offers for the models in `model_agreements`.
- The Anthropic first-time-use form, when you set `use_case_for_model_access`.
- A disabled module, which creates nothing.

With the default variables, applying this example creates nothing.

> [!WARNING]
> Setting either variable accepts legal terms on behalf of the AWS account. The
> first-time-use form cannot be changed or deleted after it is submitted. Read the
> [module README](../../modules/model-access) and get approval from whoever owns vendor
> agreements before you apply.

## Usage

Review the terms in a plan first:

```bash
terraform init
terraform plan -var 'model_agreements={"<model-id>"={}}'
```

Apply only after the terms are approved:

```bash
terraform apply -var 'model_agreements={"<model-id>"={}}'
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.53 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_model_access"></a> [model\_access](#module\_model\_access) | ../../modules/model-access | n/a |
| <a name="module_model_access_disabled"></a> [model\_access\_disabled](#module\_model\_access\_disabled) | ../../modules/model-access | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_model_agreements"></a> [model\_agreements](#input\_model\_agreements) | Marketplace models to accept the offer for, keyed by model ID. **Each entry accepts the model provider's legal and pricing terms on behalf of the account** | <pre>map(object({<br/>    offer_type = optional(string, "PUBLIC")<br/>  }))</pre> | `{}` | no |
| <a name="input_region"></a> [region](#input\_region) | Region to deploy into. Defaults to the Region set in the provider configuration | `string` | `null` | no |
| <a name="input_use_case_for_model_access"></a> [use\_case\_for\_model\_access](#input\_use\_case\_for\_model\_access) | Answers for the Anthropic first-time-use form. **Setting this submits company details to Anthropic and accepts their terms. The submission cannot be changed or deleted** | <pre>object({<br/>    company_name          = string<br/>    company_website       = string<br/>    intended_users        = string<br/>    industry_option       = string<br/>    other_industry_option = optional(string, "")<br/>    use_cases             = string<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_model_agreement_offers"></a> [model\_agreement\_offers](#output\_model\_agreement\_offers) | Terms of the offer accepted for each model. Review them in a plan before applying |
| <a name="output_model_agreements"></a> [model\_agreements](#output\_model\_agreements) | Accepted model agreements, keyed by model ID |
| <a name="output_use_case_for_model_access_submitted"></a> [use\_case\_for\_model\_access\_submitted](#output\_use\_case\_for\_model\_access\_submitted) | Whether the Anthropic first-time-use form is managed by this configuration |
<!-- END_TF_DOCS -->
