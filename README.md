<div align="center">
  <h1>terraform-aws-bedrock</h1>
  <p>Terraform modules for Amazon Bedrock, built on the <code>hashicorp/aws</code> provider alone.</p>
  <p>
    <!-- CI -->
    <a href="https://github.com/hansohn/terraform-aws-bedrock/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/hansohn/terraform-aws-bedrock/ci.yml?branch=main&label=CI&style=for-the-badge"></a>
    <!-- Tag -->
    <a href="https://github.com/hansohn/terraform-aws-bedrock/tags"><img alt="Tag" src="https://img.shields.io/github/v/tag/hansohn/terraform-aws-bedrock?sort=semver&style=for-the-badge"></a>
    <!-- License -->
    <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/hansohn/terraform-aws-bedrock?style=for-the-badge"></a>
  </p>
  <p>
    <a href="#modules">Modules</a> •
    <a href="#service-coverage">Coverage</a> •
    <a href="#usage">Usage</a> •
    <a href="#examples">Examples</a> •
    <a href="#development">Development</a> •
    <a href="#contributing">Contributing</a>
  </p>
</div>

## Overview

A set of independent submodules, one per Bedrock capability. Use one on its own for an
R&D sandbox, or compose several into an account baseline. There is no root module: like
[`terraform-aws-modules/iam`](https://github.com/terraform-aws-modules/terraform-aws-iam),
each capability lives in `modules/<name>` and is called directly.

The modules follow the [terraform-aws-modules](https://github.com/terraform-aws-modules)
interface conventions (`create`, `region`, `tags`, `create_*` toggles, provider argument
names), so they read like the rest of that ecosystem.

## Highlights

- **aws provider only** // No `awscc`, `opensearch` or `time` providers, and no provider configured inside a module
- **Current Bedrock only** // No Kendra, Agents Classic, legacy model defaults or deprecated resources. See [Migrating from aws-ia/terraform-aws-bedrock](docs/migration-from-aws-ia.md)
- **No hard-coded models** // Model and inference profile ARNs are inputs or data source lookups
- **Least privilege** // Service roles trust Bedrock only for your account and Region (`aws:SourceAccount`, `aws:SourceArn`), and the inference profile module emits a scoped consumer policy
- **Bring your own** // KMS keys, S3 buckets and IAM roles can be passed in rather than created
- **Tested** // Native `terraform test` per submodule with a mocked AWS provider, plus validated examples

## Modules

| Module | Purpose |
| ------ | ------- |
| [guardrail](modules/guardrail) | Guardrail with content, topic, word, sensitive-information and contextual grounding policies; versions; resource policy; optional account-level enforcement |
| [invocation-logging](modules/invocation-logging) | Account model invocation logging to S3 and/or CloudWatch Logs, with the delivery role and the bucket policy to attach |
| [inference-profile](modules/inference-profile) | Application inference profile for cost allocation, plus a least-privilege IAM policy for callers |
| [model-access](modules/model-access) | Marketplace model agreements and the Anthropic first-time-use form. **Accepts legal terms on your account** |
| [knowledge-base](modules/knowledge-base) | Knowledge base with a vector store that Bedrock manages, or your own S3 Vectors, OpenSearch or Aurora store; data sources; least-privilege service role |

## Service Coverage

This table shows which Amazon Bedrock features these modules support. "Planned" features have
no release date. For a feature without a module, use the AWS provider resource directly.

| Feature | Status | Module or provider resource |
| ------- | ------ | --------------------------- |
| Guardrails, versions, sharing and account-level enforcement | Available | [guardrail](modules/guardrail) |
| Model invocation logging | Available | [invocation-logging](modules/invocation-logging) |
| Application inference profiles | Available | [inference-profile](modules/inference-profile) |
| Model agreements and the Anthropic first-time-use form | Available | [model-access](modules/model-access) |
| Knowledge bases: managed, S3 Vectors, OpenSearch and Aurora | Available | [knowledge-base](modules/knowledge-base) |
| Knowledge bases: SQL (Amazon Redshift) | Planned | `aws_bedrockagent_knowledge_base` |
| Prompt Management | Planned | `aws_bedrockagent_prompt` |
| Flows | Planned | `aws_bedrockagent_flow` |
| Data Automation | Planned | `aws_bedrockdataautomation_*` |
| Provisioned Throughput | Planned | `aws_bedrock_provisioned_model_throughput` |
| Custom models | Not planned yet | `aws_bedrock_custom_model` |
| Batch inference and evaluation jobs | Not planned yet | `aws_bedrock_model_invocation_job`, `aws_bedrock_evaluation_job` |
| Agents Classic | Not supported | [Closed to new customers](https://docs.aws.amazon.com/bedrock/latest/userguide/agents-classic-maintenance-mode.html) since 2026-07-30 |

For new agents, AWS recommends Amazon Bedrock AgentCore. It is a separate service with its own
module: [terraform-aws-agentcore](https://github.com/hansohn/terraform-aws-agentcore).

## Usage

Use each module by its subdirectory path. Pin the version, because a release before 1.0 can
contain breaking changes. Each module README has more examples.

### Guardrail

```hcl
module "guardrail" {
  source  = "hansohn/bedrock/aws//modules/guardrail"
  version = "~> 0.3.0"

  name                      = "default"
  blocked_input_messaging   = "Sorry, I can't help with that request."
  blocked_outputs_messaging = "Sorry, I can't provide that response."

  content_policy_config = {
    filters_config = [
      { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "PROMPT_ATTACK", input_strength = "HIGH", output_strength = "NONE" },
    ]
  }

  tags = {
    Environment = "dev"
    Terraform   = "true"
  }
}
```

### Invocation Logging

Bedrock allows one logging configuration for each account and Region. This module replaces
an existing configuration:

```hcl
module "invocation_logging" {
  source  = "hansohn/bedrock/aws//modules/invocation-logging"
  version = "~> 0.3.0"

  cloudwatch_config = {}

  cloudwatch_log_group_retention_in_days = 30
}
```

### Inference Profile

Modules connect through outputs. A typical baseline wires a KMS key into logging and the
guardrail, then hands the guardrail to the inference profile's consumer policy so every
caller must apply it:

```hcl
module "inference_profile" {
  source  = "hansohn/bedrock/aws//modules/inference-profile"
  version = "~> 0.3.0"

  name      = "team-a"
  copy_from = "us.amazon.nova-micro-v1:0"

  create_consumer_policy    = true
  consumer_policy_guardrail = module.guardrail.consumer_policy_guardrail
}
```

See [examples/secure-baseline](examples/secure-baseline) for the full composition.

### Knowledge Base

Bedrock manages the vector store and the embedding model:

```hcl
module "knowledge_base" {
  source  = "hansohn/bedrock/aws//modules/knowledge-base"
  version = "~> 0.3.0"

  name = "docs"

  data_sources = {
    documents = {
      s3_configuration = { bucket_name = "my-documents" }
      sync_schedule    = { weekly = { day_of_week = "SUNDAY" } }
    }
  }
}
```

### Model Access

> [!WARNING]
> Each entry accepts the legal and pricing terms of the model provider for your AWS account.
> Get approval before you apply.

```hcl
module "model_access" {
  source  = "hansohn/bedrock/aws//modules/model-access"
  version = "~> 0.3.0"

  model_agreements = {
    "cohere.command-r-plus-v1:0" = {}
  }
}
```

## Examples

- [Guardrail](examples/guardrail) - Every policy type, the `STANDARD` tier, sharing, account-wide enforcement and a `DRAFT`-only guardrail
- [Invocation logging](examples/invocation-logging) - S3 and CloudWatch Logs delivery, with the bucket policy attached by the module
- [Inference profile](examples/inference-profile) - Cross-Region and single-Region profiles, with and without a guardrail requirement
- [Model access](examples/model-access) - Marketplace agreements and the Anthropic first-time-use form, off by default
- [Managed knowledge base](examples/knowledge-base-managed) - A vector store that Bedrock manages, a customer managed key and a weekly sync
- [Knowledge base with S3 Vectors](examples/knowledge-base-s3-vectors) - An S3 Vectors index that you own and an embedding model that you choose
- [Simple](examples/simple) - Minimal R&D setup: a guardrail, CloudWatch invocation logging and an inference profile
- [Secure baseline](examples/secure-baseline) - Account baseline: KMS, encrypted S3 and CloudWatch logging, a `STANDARD` tier guardrail (account-wide enforcement optional), VPC endpoints and a guarded inference profile

## Development

```bash
Available targets:

  all                                 Run all linters, the docs check, tests and example validation
  clean                               Clean everything
  dev                                 Open a Docker shell with all tools preinstalled
  docs                                Generate the terraform-docs section of every submodule README
  docs/check                          Check that every submodule README terraform-docs section is current
  help                                Help screen
  help/all                            Display help for all targets
  help/short                          This help short screen
  lint                                Run all linters
  lint/actions                        Lint and audit GitHub Actions workflows
  lint/security                       Scan Terraform for misconfigurations
  lint/terraform                      Check Terraform formatting and run tflint
  lint/yaml                           Lint YAML files
  test                                Validate every submodule and run its terraform tests
  validate/examples                   Validate every example and run its mocked tests (downloads registry modules)
  wrappers                            Generate the wrapper of every submodule
  wrappers/check                      Check that every wrapper is current
```

The optional [pre-commit](https://pre-commit.com/) config runs the same hooks as
terraform-aws-modules, except the wrapper hook. After you change a submodule input, run
`make wrappers` to regenerate `wrappers/`. It needs `pre-commit` and `hcledit`, which
`make dev` provides.

> [!NOTE]
> Mocked tests cannot catch errors that only the Bedrock API reports. Before a release,
> run `terraform plan` for each example against a real account.

## Security

To report a vulnerability, see the [Security Policy](https://github.com/hansohn/.github/blob/HEAD/SECURITY.md).
Do not open a public issue.

## Contributing

Contributions are welcome. See the [Contributing Guide](.github/CONTRIBUTING.md)
for the full workflow. Use Conventional Commit PR titles, which CI checks.

- Report bugs via [Bug Reports](https://github.com/hansohn/terraform-aws-bedrock/issues/new?template=bug-report.yml)
- Request features via [Feature Requests](https://github.com/hansohn/terraform-aws-bedrock/issues/new?template=feature-request.yml)
- Ask for help via [Support Requests](https://github.com/hansohn/terraform-aws-bedrock/issues/new?template=support-request.yml)
- Follow the [Code of Conduct](https://github.com/hansohn/.github/blob/HEAD/CODE_OF_CONDUCT.md)

## License

Apache-2.0. See [LICENSE](LICENSE).
