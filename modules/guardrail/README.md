# Amazon Bedrock Guardrail

Creates an Amazon Bedrock guardrail and, optionally, a published version, a resource-based
policy and account-level enforcement.

## Usage

### Sandbox

Iterate on the guardrail's `DRAFT` without publishing versions:

```hcl
module "guardrail" {
  source  = "hansohn/bedrock/aws//modules/guardrail"
  version = "~> 0.2.0"

  name                      = "sandbox"
  blocked_input_messaging   = "Sorry, I can't help with that request."
  blocked_outputs_messaging = "Sorry, I can't provide that response."

  content_policy_config = {
    filters_config = [
      { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "PROMPT_ATTACK", input_strength = "HIGH", output_strength = "NONE" },
    ]
  }

  create_version = false
}
```

### Account Baseline

A `STANDARD` tier guardrail encrypted with a customer managed key, enforced on every model
invocation in the account and Region:

```hcl
module "guardrail" {
  source  = "hansohn/bedrock/aws//modules/guardrail"
  version = "~> 0.2.0"

  name                      = "baseline"
  blocked_input_messaging   = "This request was blocked by your organization's AI usage policy."
  blocked_outputs_messaging = "This response was blocked by your organization's AI usage policy."
  kms_key_arn               = module.kms.key_arn

  cross_region_config = {
    guardrail_profile_identifier = "us.guardrail.v1:0"
  }

  content_policy_config = {
    tier_config = { tier_name = "STANDARD" }
    filters_config = [
      { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "PROMPT_ATTACK", input_strength = "HIGH", output_strength = "NONE" },
    ]
  }

  sensitive_information_policy_config = {
    pii_entities_config = [
      { type = "AWS_SECRET_KEY", action = "BLOCK" },
      { type = "EMAIL", action = "ANONYMIZE" },
    ]
  }

  contextual_grounding_policy_config = {
    filters_config = [
      { type = "GROUNDING", threshold = 0.75 },
      { type = "RELEVANCE", threshold = 0.75 },
    ]
  }

  version_skip_destroy          = true
  create_enforced_configuration = true

  tags = {
    Environment = "prod"
  }
}
```

### Share With an AWS Organization

```hcl
module "guardrail" {
  source  = "hansohn/bedrock/aws//modules/guardrail"
  version = "~> 0.2.0"

  # ... guardrail configuration ...

  create_resource_policy = true
  resource_policy_statements = {
    organization = {
      actions    = ["bedrock:ApplyGuardrail", "bedrock:GetGuardrail"]
      principals = [{ type = "AWS", identifiers = ["*"] }]
      condition = [
        { test = "StringEquals", variable = "aws:PrincipalOrgID", values = ["o-exampleorgid"] },
      ]
    }
  }
}
```

## Notes

- **Versions.** With `create_version = true` (the default), any change to the guardrail,
  including its tags, publishes a new numbered version. The new version is created before
  the old one is removed, so enforcement never points at a deleted version. Set
  `version_skip_destroy = true` to keep old versions for callers that pin one.
- **`STANDARD` tier.** The `STANDARD` content and topic tiers require `cross_region_config`.
  Pass a guardrail profile ID such as `us.guardrail.v1:0` and the module expands it to the
  ARN in the guardrail's Region.
- **Account-level enforcement.** `create_enforced_configuration` applies the guardrail to
  every model invocation in the account and Region, not only to this module's consumers.
  Only one enforced configuration should manage an account and Region.
- **Customer managed keys.** Callers of a guardrail encrypted with `kms_key_arn` need
  `kms:Decrypt` on the key. The [inference-profile](../inference-profile) consumer policy
  grants it when you pass the key ARN.
- **IAM enforcement.** Use the `guardrail_identifier` output with the
  `bedrock:GuardrailIdentifier` condition key to require this guardrail in IAM policies.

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
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_bedrock_enforced_guardrail_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrock_enforced_guardrail_configuration) | resource |
| [aws_bedrock_guardrail.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrock_guardrail) | resource |
| [aws_bedrock_guardrail_resource_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrock_guardrail_resource_policy) | resource |
| [aws_bedrock_guardrail_version.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrock_guardrail_version) | resource |
| [terraform_data.draft](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_blocked_input_messaging"></a> [blocked\_input\_messaging](#input\_blocked\_input\_messaging) | Message to return when the guardrail blocks a prompt | `string` | `null` | no |
| <a name="input_blocked_outputs_messaging"></a> [blocked\_outputs\_messaging](#input\_blocked\_outputs\_messaging) | Message to return when the guardrail blocks a model response | `string` | `null` | no |
| <a name="input_content_policy_config"></a> [content\_policy\_config](#input\_content\_policy\_config) | Content filters for harmful categories (`HATE`, `INSULTS`, `SEXUAL`, `VIOLENCE`, `MISCONDUCT`, `PROMPT_ATTACK`) and the content policy tier (`CLASSIC` or `STANDARD`) | <pre>object({<br/>    filters_config = optional(list(object({<br/>      type              = string<br/>      input_strength    = string<br/>      output_strength   = string<br/>      input_action      = optional(string)<br/>      input_enabled     = optional(bool)<br/>      input_modalities  = optional(list(string))<br/>      output_action     = optional(string)<br/>      output_enabled    = optional(bool)<br/>      output_modalities = optional(list(string))<br/>    })), [])<br/>    tier_config = optional(object({<br/>      tier_name = string<br/>    }))<br/>  })</pre> | `null` | no |
| <a name="input_contextual_grounding_policy_config"></a> [contextual\_grounding\_policy\_config](#input\_contextual\_grounding\_policy\_config) | Contextual grounding filters (`GROUNDING`, `RELEVANCE`) and their thresholds, for detecting hallucinated or irrelevant responses | <pre>object({<br/>    filters_config = list(object({<br/>      type      = string<br/>      threshold = number<br/>    }))<br/>  })</pre> | `null` | no |
| <a name="input_create"></a> [create](#input\_create) | Determines whether resources will be created (affects all resources) | `bool` | `true` | no |
| <a name="input_create_enforced_configuration"></a> [create\_enforced\_configuration](#input\_create\_enforced\_configuration) | Determines whether this guardrail is enforced on every model invocation in the account and Region. This affects all callers in the account, not only this module's consumers | `bool` | `false` | no |
| <a name="input_create_resource_policy"></a> [create\_resource\_policy](#input\_create\_resource\_policy) | Determines whether a resource-based policy is attached to the guardrail, for example to share it with an AWS Organization | `bool` | `false` | no |
| <a name="input_create_version"></a> [create\_version](#input\_create\_version) | Determines whether a numbered guardrail version is published. A new version is published whenever the guardrail changes, except for tag-only changes. Account-level enforcement requires a numbered version | `bool` | `true` | no |
| <a name="input_cross_region_config"></a> [cross\_region\_config](#input\_cross\_region\_config) | Cross-Region inference for the guardrail, which the `STANDARD` tier requires. `guardrail_profile_identifier` takes a guardrail profile ARN or ID (for example `us.guardrail.v1:0`); an ID is expanded to an ARN in the guardrail's Region. The value must be known at plan time | <pre>object({<br/>    guardrail_profile_identifier = string<br/>  })</pre> | `null` | no |
| <a name="input_description"></a> [description](#input\_description) | Description of the guardrail | `string` | `null` | no |
| <a name="input_enforced_configuration"></a> [enforced\_configuration](#input\_enforced\_configuration) | Which models the account-level enforcement applies to (`included_models = ["ALL"]` when omitted) and how much of each request is guarded (`SELECTIVE` or `COMPREHENSIVE`) | <pre>object({<br/>    model_enforcement = optional(object({<br/>      included_models = list(string)<br/>      excluded_models = optional(list(string), [])<br/>    }))<br/>    selective_content_guarding = optional(object({<br/>      messages = optional(string)<br/>      system   = optional(string)<br/>    }))<br/>  })</pre> | `{}` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | ARN of the customer managed KMS key used to encrypt the guardrail at rest. Defaults to an AWS owned key | `string` | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the guardrail | `string` | `null` | no |
| <a name="input_override_resource_policy_documents"></a> [override\_resource\_policy\_documents](#input\_override\_resource\_policy\_documents) | List of IAM policy documents that are merged together into the resource policy. In merging, statements with non-blank `sid`s will override statements with the same `sid` | `list(string)` | `[]` | no |
| <a name="input_region"></a> [region](#input\_region) | Region where the resource(s) will be managed. Defaults to the Region set in the provider configuration | `string` | `null` | no |
| <a name="input_resource_policy_statements"></a> [resource\_policy\_statements](#input\_resource\_policy\_statements) | A map of IAM policy [statements](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document#statement) for the resource policy. `resources` defaults to the guardrail ARN | <pre>map(object({<br/>    sid           = optional(string)<br/>    actions       = optional(list(string))<br/>    not_actions   = optional(list(string))<br/>    effect        = optional(string, "Allow")<br/>    resources     = optional(list(string))<br/>    not_resources = optional(list(string))<br/>    principals = optional(list(object({<br/>      type        = string<br/>      identifiers = list(string)<br/>    })))<br/>    not_principals = optional(list(object({<br/>      type        = string<br/>      identifiers = list(string)<br/>    })))<br/>    condition = optional(list(object({<br/>      test     = string<br/>      variable = string<br/>      values   = list(string)<br/>    })))<br/>  }))</pre> | `null` | no |
| <a name="input_sensitive_information_policy_config"></a> [sensitive\_information\_policy\_config](#input\_sensitive\_information\_policy\_config) | PII entity and custom regex filters, each with an action of `BLOCK`, `ANONYMIZE` or `NONE` | <pre>object({<br/>    pii_entities_config = optional(list(object({<br/>      type           = string<br/>      action         = string<br/>      input_action   = optional(string)<br/>      input_enabled  = optional(bool)<br/>      output_action  = optional(string)<br/>      output_enabled = optional(bool)<br/>    })), [])<br/>    regexes_config = optional(list(object({<br/>      name           = string<br/>      pattern        = string<br/>      action         = string<br/>      description    = optional(string)<br/>      input_action   = optional(string)<br/>      input_enabled  = optional(bool)<br/>      output_action  = optional(string)<br/>      output_enabled = optional(bool)<br/>    })), [])<br/>  })</pre> | `null` | no |
| <a name="input_source_resource_policy_documents"></a> [source\_resource\_policy\_documents](#input\_source\_resource\_policy\_documents) | List of IAM policy documents that are merged together into the resource policy. Statements must have unique `sid`s | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | A map of tags to add to all resources | `map(string)` | `{}` | no |
| <a name="input_timeouts"></a> [timeouts](#input\_timeouts) | Create, update and delete timeouts for the guardrail | <pre>object({<br/>    create = optional(string)<br/>    update = optional(string)<br/>    delete = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_topic_policy_config"></a> [topic\_policy\_config](#input\_topic\_policy\_config) | Denied topics and the topic policy tier (`CLASSIC` or `STANDARD`) | <pre>object({<br/>    topics_config = list(object({<br/>      name       = string<br/>      definition = string<br/>      examples   = optional(list(string))<br/>      type       = optional(string, "DENY")<br/>    }))<br/>    tier_config = optional(object({<br/>      tier_name = string<br/>    }))<br/>  })</pre> | `null` | no |
| <a name="input_version_description"></a> [version\_description](#input\_version\_description) | Description of the guardrail version | `string` | `null` | no |
| <a name="input_version_skip_destroy"></a> [version\_skip\_destroy](#input\_version\_skip\_destroy) | Whether to keep superseded guardrail versions instead of deleting them. Keep them if callers pin a specific version | `bool` | `null` | no |
| <a name="input_word_policy_config"></a> [word\_policy\_config](#input\_word\_policy\_config) | Custom blocked words and managed word lists (for example `PROFANITY`) | <pre>object({<br/>    managed_word_lists_config = optional(list(object({<br/>      type           = string<br/>      input_action   = optional(string)<br/>      input_enabled  = optional(bool)<br/>      output_action  = optional(string)<br/>      output_enabled = optional(bool)<br/>    })), [])<br/>    words_config = optional(list(object({<br/>      text           = string<br/>      input_action   = optional(string)<br/>      input_enabled  = optional(bool)<br/>      output_action  = optional(string)<br/>      output_enabled = optional(bool)<br/>    })), [])<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_consumer_policy_guardrail"></a> [consumer\_policy\_guardrail](#output\_consumer\_policy\_guardrail) | Guardrail in the shape the `inference-profile` module's `consumer_policy_guardrail` input takes. Every attribute is null when `create` is `false` |
| <a name="output_enforced_configuration_id"></a> [enforced\_configuration\_id](#output\_enforced\_configuration\_id) | ID of the account-level enforced guardrail configuration |
| <a name="output_guardrail_arn"></a> [guardrail\_arn](#output\_guardrail\_arn) | ARN of the guardrail |
| <a name="output_guardrail_id"></a> [guardrail\_id](#output\_guardrail\_id) | ID of the guardrail |
| <a name="output_guardrail_identifier"></a> [guardrail\_identifier](#output\_guardrail\_identifier) | Guardrail ARN qualified with its published version (`<arn>:<version>`), or the unqualified ARN for `DRAFT`. This is the value the `bedrock:GuardrailIdentifier` IAM condition key matches |
| <a name="output_guardrail_profile_arn"></a> [guardrail\_profile\_arn](#output\_guardrail\_profile\_arn) | ARN of the guardrail profile used for cross-Region inference, if configured |
| <a name="output_guardrail_status"></a> [guardrail\_status](#output\_guardrail\_status) | Status of the guardrail |
| <a name="output_resource_policy"></a> [resource\_policy](#output\_resource\_policy) | Resource-based policy attached to the guardrail |
| <a name="output_version"></a> [version](#output\_version) | Published version number of the guardrail, or `DRAFT` when no version is published |
<!-- END_TF_DOCS -->
