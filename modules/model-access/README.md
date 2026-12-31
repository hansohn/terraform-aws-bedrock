# Amazon Bedrock Model Access

Accepts AWS Marketplace offers for Bedrock models and submits the Anthropic first-time-use
form, so model access can be managed as code.

> [!WARNING]
> **Applying this module accepts legal terms on behalf of the AWS account.** Each entry in
> `model_agreements` accepts that model provider's legal and pricing terms.
> `create_use_case_for_model_access` sends your company details to Anthropic and cannot be
> changed or deleted afterwards. Review the terms (see the `model_agreement_offers` output
> from a plan) and get approval from whoever owns vendor agreements before applying.

## Usage

```hcl
module "model_access" {
  source  = "hansohn/bedrock/aws//modules/model-access"
  version = "~> 0.3.0"

  model_agreements = {
    "cohere.command-r-plus-v1:0" = {}
  }

  create_use_case_for_model_access = true
  use_case_for_model_access = {
    company_name    = "Example Corp"
    company_website = "https://example.com"
    intended_users  = "0"
    industry_option = "Technology"
    use_cases       = "Internal developer tooling and document summarization"
  }
}
```

## Notes

- **Most models need nothing.** Bedrock enables serverless foundation models automatically.
  Use this module only for models sold through AWS Marketplace and for Anthropic's
  one-time form.
- **Offer tokens.** The module accepts the current `PUBLIC` offer for each model. Later
  token changes are ignored, because an accepted agreement remains valid.
- **Deletion.** `terraform destroy` removes the use-case form from state only; the
  submission itself cannot be deleted.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.53 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.53 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_bedrock_foundation_model_agreement.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrock_foundation_model_agreement) | resource |
| [aws_bedrock_use_case_for_model_access.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrock_use_case_for_model_access) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_create"></a> [create](#input\_create) | Determines whether resources will be created (affects all resources) | `bool` | `true` | no |
| <a name="input_create_use_case_for_model_access"></a> [create\_use\_case\_for\_model\_access](#input\_create\_use\_case\_for\_model\_access) | Determines whether the Anthropic first-time-use form is submitted for the account. **This submits company details to Anthropic and accepts their terms.** It cannot be changed or deleted afterwards: `terraform destroy` only removes it from state | `bool` | `false` | no |
| <a name="input_model_agreements"></a> [model\_agreements](#input\_model\_agreements) | Marketplace models to accept the offer for, keyed by model ID (for example `cohere.command-r-plus-v1:0`). **Each entry accepts the model provider's legal and pricing terms on behalf of the account.** `offer_type` defaults to `PUBLIC` | <pre>map(object({<br/>    offer_type = optional(string, "PUBLIC")<br/>  }))</pre> | `{}` | no |
| <a name="input_region"></a> [region](#input\_region) | Region where the resource(s) will be managed. Defaults to the Region set in the provider configuration | `string` | `null` | no |
| <a name="input_use_case_for_model_access"></a> [use\_case\_for\_model\_access](#input\_use\_case\_for\_model\_access) | Answers for the Anthropic first-time-use form | <pre>object({<br/>    company_name          = string<br/>    company_website       = string<br/>    intended_users        = string<br/>    industry_option       = string<br/>    other_industry_option = optional(string, "")<br/>    use_cases             = string<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_model_agreement_offers"></a> [model\_agreement\_offers](#output\_model\_agreement\_offers) | Terms of the offer accepted for each model (legal, pricing, support and validity), keyed by model ID |
| <a name="output_model_agreements"></a> [model\_agreements](#output\_model\_agreements) | Accepted model agreements, keyed by model ID |
| <a name="output_use_case_for_model_access_submitted"></a> [use\_case\_for\_model\_access\_submitted](#output\_use\_case\_for\_model\_access\_submitted) | Whether the Anthropic first-time-use form is managed by this module |
<!-- END_TF_DOCS -->
