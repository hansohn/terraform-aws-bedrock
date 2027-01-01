# Migrating From aws-ia/terraform-aws-bedrock

This module is not a drop-in replacement for
[aws-ia/terraform-aws-bedrock](https://github.com/aws-ia/terraform-aws-bedrock). It covers
the same concepts with current Bedrock features, uses only the `hashicorp/aws` provider,
and splits the single root module into focused submodules.

## What Changed

| aws-ia | This module |
| ------ | ----------- |
| One root module with ~270 inputs and `create_*` toggles | One submodule per capability under `modules/`, composed in your configuration |
| `awscc` provider for guardrails, agents and other resources | `hashicorp/aws` only |
| `random_string` name prefix on every resource | You choose names. IAM names use `*_use_name_prefix` |
| `time_sleep` waits for IAM propagation | Ordering through resource dependencies |
| OpenSearch Serverless created through the `opensearch` provider | Knowledge bases default to the Bedrock-managed vector store. For OpenSearch, pass an existing collection or domain |
| Kendra index provisioning (`create_kendra_config`) | Not supported. Amazon Kendra closed to new customers on 2026-07-30; use a managed knowledge base |
| No invocation logging, VPC endpoint or KMS guidance | `invocation-logging` submodule; `examples/secure-baseline` composes terraform-aws-modules `kms`, `s3-bucket` and `vpc-endpoints` |

## Input Mapping

### Guardrail

| aws-ia | `modules/guardrail` |
| ------ | ------------------- |
| `create_guardrail` | `create` |
| `guardrail_name`, `guardrail_description` | `name`, `description` |
| `guardrail_kms_key_arn` | `kms_key_arn` |
| `guardrail_tags` | `tags` |
| `guardrail_cross_region_config` | `cross_region_config` |
| `blocked_input_messaging`, `blocked_outputs_messaging` | Same names |
| `filters_config` | `content_policy_config.filters_config` |
| `contextual_grounding_policy_filters` | `contextual_grounding_policy_config.filters_config` |
| `pii_entities_config`, `regexes_config` | `sensitive_information_policy_config.pii_entities_config`, `.regexes_config` |
| `topics_config`, `topics_tier_config` | `topic_policy_config.topics_config`, `.tier_config` |
| `words_config`, `managed_word_lists_config` | `word_policy_config.words_config`, `.managed_word_lists_config` |

New: published versions on change (`create_version`), resource policies
(`create_resource_policy`) and account-level enforcement (`create_enforced_configuration`).

### Application Inference Profile

| aws-ia | `modules/inference-profile` |
| ------ | --------------------------- |
| `create_app_inference_profile` | `create` |
| `app_inference_profile_name`, `app_inference_profile_description` | `name`, `description` |
| `app_inference_profile_model_source` | `copy_from` (also accepts a system profile ID) |
| `app_inference_profile_tags` | `tags` |

New: a least-privilege consumer IAM policy (`create_consumer_policy`), optionally
requiring a guardrail (`consumer_policy_guardrail`).

### Not Available

| aws-ia feature | Status |
| -------------- | ------ |
| SQL (Amazon Redshift) knowledge bases | Planned |
| Prompts and flows | Planned |
| Bedrock Data Automation | Planned |
| Data source types other than S3 for your own vector store | Not planned yet. A managed knowledge base accepts other connectors |
| MongoDB Atlas, Pinecone and Neptune Analytics vector stores | Not planned yet |
| Context enrichment, Lambda transformations and supplemental data storage for knowledge bases | Not planned yet |
| Automated Reasoning policies for guardrails | Not planned yet |
| Custom models | Not planned yet |
| Agents, agent collaborators and action groups | Not supported. See [Agents](#agents) |

### Agents

AWS [closed Agents Classic to new customers](https://docs.aws.amazon.com/bedrock/latest/userguide/agents-classic-maintenance-mode.html)
on 2026-07-30, so this module does not support it.

- **Existing agents:** they continue to work, and AWS has no planned end-of-life date. Keep them
  in aws-ia, or manage them with the `aws_bedrockagent_agent*` resources.
- **New agents:** AWS recommends Amazon Bedrock AgentCore. Use
  [terraform-aws-agentcore](https://github.com/hansohn/terraform-aws-agentcore).

## Moving Existing Resources

Resource addresses and, for `awscc` resources, resource types differ, so `terraform state mv`
does not apply. For each resource you want to keep:

1. Add the new submodule with the same configuration.
2. Add an `import` block for the existing resource, for example:

   ```hcl
   import {
     to = module.guardrail.aws_bedrock_guardrail.this[0]
     id = "<guardrail-id>,DRAFT"
   }
   ```

3. Add a `removed` block (with `lifecycle { destroy = false }`) for the old aws-ia address,
   so Terraform stops managing it there without deleting it.
4. Run `terraform plan` and resolve any differences before applying.

Check each resource's import ID format in the
[AWS provider documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs).
