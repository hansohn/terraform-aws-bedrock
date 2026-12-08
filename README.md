<div align="center">
  <h1>terraform-aws-module-template</h1>
  <p>Template repository for Terraform AWS modules, with CI, linting, tests and generated docs.</p>
  <p>
    <!-- CI -->
    <a href="https://github.com/hansohn/terraform-aws-module-template/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/hansohn/terraform-aws-module-template/ci.yml?branch=main&label=CI&style=for-the-badge"></a>
    <!-- Tag -->
    <a href="https://github.com/hansohn/terraform-aws-module-template/tags"><img alt="Tag" src="https://img.shields.io/github/v/tag/hansohn/terraform-aws-module-template?sort=semver&style=for-the-badge"></a>
    <!-- License -->
    <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/hansohn/terraform-aws-module-template?style=for-the-badge"></a>
  </p>
  <p>
    <a href="#quick-start">Quick Start</a> •
    <a href="#usage">Usage</a> •
    <a href="#examples">Examples</a> •
    <a href="#development">Development</a> •
    <a href="#contributing">Contributing</a>
  </p>
</div>

## Overview

A starting point for new Terraform AWS modules. It ships a typed and validated
module skeleton, an example, native `terraform test` tests, tflint and
terraform-docs config, and CI that checks the module against the oldest and
newest supported Terraform versions.

## Highlights

- **Tested** // Native `terraform test` with a mocked AWS provider, so no credentials are needed
- **Linted** // `terraform fmt`, tflint (terraform and aws rulesets), trivy, yamllint, actionlint and zizmor
- **Generated docs** // terraform-docs injects inputs, outputs and requirements into this README, and CI fails if they are stale
- **Version coverage** // CI validates on the pinned tooling image and on the minimum Terraform version
- **Renovate** // Keeps providers, the tflint plugin, actions and tool pins current

## Prerequisites

- Make
- Git
- Either [Docker](https://docs.docker.com/get-docker/), for `make dev`, or these tools installed locally:
  - [Terraform](https://developer.hashicorp.com/terraform) `>= 1.9`
  - [tflint](https://github.com/terraform-linters/tflint)
  - [terraform-docs](https://terraform-docs.io/)
  - [yamllint](https://yamllint.readthedocs.io/)
  - [actionlint](https://github.com/rhysd/actionlint)
  - [zizmor](https://docs.zizmor.sh/)
  - [trivy](https://trivy.dev/) (optional)

## Quick Start

<!-- template-only:start -->
Create a new module repository from this template:

```bash
gh repo create terraform-aws-<name> --template hansohn/terraform-aws-module-template --public --clone
cd terraform-aws-<name>
```

Then update these files for the new module:

- `README.md`: name, description, Highlights, and the Usage `source`
- `variables.tf`, `main.tf`, `outputs.tf`: the module's inputs, resources and outputs
- `tests/`: `terraform test` cases for the new resources
- `examples/complete/`: a working example that calls the module
- `.github/CODEOWNERS`: code owners for the new repository
<!-- template-only:end -->

## Usage

```hcl
module "example" {
  source = "hansohn/module-template/aws"

  name = "example"
}
```

## Examples

- [Complete](examples/complete) - Complete Example

## Development

```bash
Available targets:

  all                                 Run all linters, the docs check and tests
  clean                               Clean everything
  dev                                 Open a Docker shell with all tools preinstalled
  docs                                Generate the terraform-docs section of the README
  docs/check                          Check that the README terraform-docs section is current
  help                                Help screen
  help/all                            Display help for all targets
  help/short                          This help short screen
  lint                                Run all linters
  lint/actions                        Lint and audit GitHub Actions workflows
  lint/security                       Scan Terraform for misconfigurations
  lint/terraform                      Check Terraform formatting and run tflint
  lint/yaml                           Lint YAML files
  test                                Validate the module and run terraform test
```

> [!TIP]
> Add a `## Help text` comment above a target to list it in `make help`.

## Security

To report a vulnerability, see the [Security Policy](https://github.com/hansohn/.github/blob/HEAD/SECURITY.md).
Do not open a public issue.

## Contributing

Contributions are welcome. See the [Contributing Guide](https://github.com/hansohn/.github/blob/HEAD/CONTRIBUTING.md)
for the full workflow. Use Conventional Commit PR titles, which CI checks.

- Report bugs via [Bug Reports](https://github.com/hansohn/terraform-aws-module-template/issues/new?template=bug-report.yml)
- Request features via [Feature Requests](https://github.com/hansohn/terraform-aws-module-template/issues/new?template=feature-request.yml)
- Ask for help via [Support Requests](https://github.com/hansohn/terraform-aws-module-template/issues/new?template=support-request.yml)
- Follow the [Code of Conduct](https://github.com/hansohn/.github/blob/HEAD/CODE_OF_CONDUCT.md)

## License

Apache-2.0. See [LICENSE](LICENSE).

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

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_name"></a> [name](#input\_name) | Name used to identify resources created by this module. | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to all resources created by this module. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_partition"></a> [partition](#output\_partition) | AWS partition the module is running in. |
| <a name="output_tags"></a> [tags](#output\_tags) | Tags applied to resources created by this module. |
<!-- END_TF_DOCS -->
