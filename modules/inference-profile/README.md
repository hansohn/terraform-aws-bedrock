# Amazon Bedrock Application Inference Profile

Creates an application inference profile, which gives a team or workload its own model
endpoint for cost allocation and usage tracking, and a least-privilege IAM policy for
calling it.

## Usage

### Cross-Region Profile

Copy a system-defined inference profile by ID. The module looks up its ARN:

```hcl
module "inference_profile" {
  source  = "hansohn/bedrock/aws//modules/inference-profile"
  version = "~> 0.2.0"

  name      = "team-a-claude"
  copy_from = "us.anthropic.claude-sonnet-4-5-20250929-v1:0"

  tags = {
    CostCenter = "team-a"
  }
}
```

List the system-defined profiles available in your Region with
`aws bedrock list-inference-profiles --type-equals SYSTEM_DEFINED`.

### Guarded Consumer Policy

Create an IAM policy that only allows invocations through this profile that apply a
specific guardrail version:

```hcl
module "inference_profile" {
  source  = "hansohn/bedrock/aws//modules/inference-profile"
  version = "~> 0.2.0"

  name      = "team-a-claude"
  copy_from = "us.anthropic.claude-sonnet-4-5-20250929-v1:0"

  create_consumer_policy    = true
  consumer_policy_guardrail = module.guardrail.consumer_policy_guardrail
}

resource "aws_iam_role_policy_attachment" "app" {
  role       = aws_iam_role.app.name
  policy_arn = module.inference_profile.consumer_policy_arn
}
```

For a guardrail that the `guardrail` module does not manage, write the object yourself:

```hcl
consumer_policy_guardrail = {
  arn         = "arn:aws:bedrock:us-east-1:111122223333:guardrail/abc123"
  version     = "1"
  profile_arn = "arn:aws:bedrock:us-east-1:111122223333:guardrail-profile/us.guardrail.v1:0"
  kms_key_arn = "arn:aws:kms:us-east-1:111122223333:key/11111111-1111-1111-1111-111111111111"
}
```

Set `profile_arn` only for a cross-Region guardrail, and `kms_key_arn` only for a guardrail
with a customer managed key. Callers get access denied errors when one is missing.

## Notes

- **`copy_from`.** Accepts a system-defined inference profile ID or ARN (cross-Region
  routing) or a foundation model ARN (single Region). Invoke the model with the profile's
  `arn` as the model ID.
- **Consumer policy.** Follows the
  [AWS pattern](https://docs.aws.amazon.com/bedrock/latest/userguide/inference-profiles-prereq.html):
  callers may invoke the profile, and the underlying foundation models only through it
  (`bedrock:InferenceProfileArn`). Models are granted in every Region (`*`), which also
  covers global profiles, because the condition limits use to this profile.
- **Guardrail requirement.** With `consumer_policy_guardrail`, requests must specify that
  guardrail (and version, when given); all others are explicitly denied. Include
  `kms_key_arn` when the guardrail uses a customer managed key, so callers can decrypt it.
- **Cost allocation.** Activate the profile's tags as cost allocation tags in AWS Billing to
  see spend per profile.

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
| [aws_bedrock_inference_profile.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrock_inference_profile) | resource |
| [aws_iam_policy.consumer](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_consumer_policy_actions"></a> [consumer\_policy\_actions](#input\_consumer\_policy\_actions) | Invocation actions granted by the consumer policy. The defaults also cover the Converse and ConverseStream APIs | `list(string)` | <pre>[<br/>  "bedrock:InvokeModel",<br/>  "bedrock:InvokeModelWithResponseStream"<br/>]</pre> | no |
| <a name="input_consumer_policy_description"></a> [consumer\_policy\_description](#input\_consumer\_policy\_description) | Description of the consumer IAM policy | `string` | `null` | no |
| <a name="input_consumer_policy_guardrail"></a> [consumer\_policy\_guardrail](#input\_consumer\_policy\_guardrail) | Guardrail every invocation must apply. When set, the consumer policy only allows requests through this profile that specify this guardrail (and `version`, when given; `DRAFT` or `null` means the unqualified ARN) and denies all others, using the `bedrock:GuardrailIdentifier` condition key. Set `profile_arn` for a guardrail with `cross_region_config`, so callers can apply it in every destination Region. Set `kms_key_arn` when the guardrail is encrypted with a customer managed key, so callers can decrypt it. The `guardrail` module's `consumer_policy_guardrail` output sets all of these | <pre>object({<br/>    arn         = string<br/>    version     = optional(string)<br/>    profile_arn = optional(string)<br/>    kms_key_arn = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_consumer_policy_name"></a> [consumer\_policy\_name](#input\_consumer\_policy\_name) | Name of the consumer IAM policy. Defaults to `name` | `string` | `null` | no |
| <a name="input_consumer_policy_path"></a> [consumer\_policy\_path](#input\_consumer\_policy\_path) | Path of the consumer IAM policy | `string` | `null` | no |
| <a name="input_consumer_policy_tags"></a> [consumer\_policy\_tags](#input\_consumer\_policy\_tags) | A map of additional tags to add to the consumer IAM policy | `map(string)` | `{}` | no |
| <a name="input_consumer_policy_use_name_prefix"></a> [consumer\_policy\_use\_name\_prefix](#input\_consumer\_policy\_use\_name\_prefix) | Determines whether the consumer IAM policy name is used as a prefix | `bool` | `true` | no |
| <a name="input_copy_from"></a> [copy\_from](#input\_copy\_from) | Model the profile routes to: a foundation model ARN (single Region), a system-defined inference profile ARN (cross-Region), or a system-defined inference profile ID such as `us.anthropic.claude-sonnet-4-5-20250929-v1:0`, which is looked up in the profile's Region. The value must be known at plan time | `string` | `null` | no |
| <a name="input_create"></a> [create](#input\_create) | Determines whether resources will be created (affects all resources) | `bool` | `true` | no |
| <a name="input_create_consumer_policy"></a> [create\_consumer\_policy](#input\_create\_consumer\_policy) | Determines whether an IAM policy is created that lets callers invoke models only through this inference profile. The policy document is available as `consumer_policy_json` either way | `bool` | `false` | no |
| <a name="input_description"></a> [description](#input\_description) | Description of the application inference profile | `string` | `null` | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the application inference profile | `string` | `null` | no |
| <a name="input_override_consumer_policy_documents"></a> [override\_consumer\_policy\_documents](#input\_override\_consumer\_policy\_documents) | List of IAM policy documents that are merged together into the consumer policy. Statements with non-blank `sid`s override statements with the same `sid` | `list(string)` | `[]` | no |
| <a name="input_region"></a> [region](#input\_region) | Region where the resource(s) will be managed. Defaults to the Region set in the provider configuration | `string` | `null` | no |
| <a name="input_source_consumer_policy_documents"></a> [source\_consumer\_policy\_documents](#input\_source\_consumer\_policy\_documents) | List of IAM policy documents that are merged together into the consumer policy. Statements must have unique `sid`s | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | A map of tags to add to all resources. Tags on the inference profile appear in cost allocation reports | `map(string)` | `{}` | no |
| <a name="input_timeouts"></a> [timeouts](#input\_timeouts) | Create, update and delete timeouts for the inference profile | <pre>object({<br/>    create = optional(string)<br/>    update = optional(string)<br/>    delete = optional(string)<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | ARN of the application inference profile. Pass it as the model ID when invoking Bedrock |
| <a name="output_consumer_policy_arn"></a> [consumer\_policy\_arn](#output\_consumer\_policy\_arn) | ARN of the consumer IAM policy |
| <a name="output_consumer_policy_json"></a> [consumer\_policy\_json](#output\_consumer\_policy\_json) | IAM policy document that lets callers invoke models only through this inference profile, and only with `consumer_policy_guardrail` when set |
| <a name="output_consumer_policy_name"></a> [consumer\_policy\_name](#output\_consumer\_policy\_name) | Name of the consumer IAM policy |
| <a name="output_id"></a> [id](#output\_id) | ID of the application inference profile |
| <a name="output_model_arns"></a> [model\_arns](#output\_model\_arns) | Foundation model ARNs the profile routes to, one per Region |
| <a name="output_name"></a> [name](#output\_name) | Name of the application inference profile |
| <a name="output_status"></a> [status](#output\_status) | Status of the application inference profile |
| <a name="output_type"></a> [type](#output\_type) | Type of the inference profile (`APPLICATION`) |
<!-- END_TF_DOCS -->
