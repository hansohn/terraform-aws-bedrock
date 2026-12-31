# Contributing to terraform-aws-bedrock

Thank you for your interest in contributing to terraform-aws-bedrock! This document provides guidelines and instructions for contributing to this project.

## Table of Contents

- [Code of Conduct](#code-of-conduct)
- [Getting Started](#getting-started)
- [Development Setup](#development-setup)
- [How to Contribute](#how-to-contribute)
- [Coding Standards](#coding-standards)
- [Testing](#testing)
- [Pull Request Process](#pull-request-process)
- [Reporting Issues](#reporting-issues)

## Code of Conduct

This project adheres to a [Code of Conduct](https://github.com/hansohn/.github/blob/HEAD/CODE_OF_CONDUCT.md). By participating, you are expected to uphold this code. Please report unacceptable behavior to [conduct@hansohn.io](mailto:conduct@hansohn.io).

## Getting Started

Before you begin contributing, please:

1. Read the [README.md](../README.md) to understand the project
2. Check existing [issues](https://github.com/hansohn/terraform-aws-bedrock/issues) and [pull requests](https://github.com/hansohn/terraform-aws-bedrock/pulls)
3. Ask questions with a [Support Request](https://github.com/hansohn/terraform-aws-bedrock/issues/new?template=support-request.yml)

## Development Setup

### Prerequisites

- [Make](https://www.gnu.org/software/make/) installed
- [Git](https://git-scm.com/) for version control
- One of:
  - [Docker](https://docs.docker.com/get-docker/) installed and running. The
    [`hansohn/terraform-aws`](https://hub.docker.com/r/hansohn/terraform-aws) image
    ships `terraform`, `tflint` and `terraform-docs`, so `make dev` needs nothing else.
  - The tools installed locally: [Terraform](https://developer.hashicorp.com/terraform) `>= 1.9`,
    [tflint](https://github.com/terraform-linters/tflint), [terraform-docs](https://terraform-docs.io/),
    [yamllint](https://yamllint.readthedocs.io/), [actionlint](https://github.com/rhysd/actionlint),
    [zizmor](https://docs.zizmor.sh/) and, optionally, [trivy](https://trivy.dev/).
    `make wrappers` also needs [pre-commit](https://pre-commit.com/) and
    [hcledit](https://github.com/minamijoyo/hcledit).

### Local Development

1. **Fork and clone the repository:**
   ```bash
   git clone https://github.com/YOUR-USERNAME/terraform-aws-bedrock.git
   cd terraform-aws-bedrock
   ```

2. **Optionally, start a dev shell** (pulls the tooling image and mounts the repo):
   ```bash
   make dev
   ```

3. **Run the checks** (on the host or inside the dev shell):
   ```bash
   make help   # list targets
   make all    # lint, docs check and tests
   ```

## How to Contribute

### Types of Contributions

We welcome various types of contributions:

- **Bug fixes**: Fix issues or unexpected behavior
- **Feature additions**: Add new resources, variables, or outputs
- **Documentation improvements**: Enhance or clarify documentation
- **CI/CD improvements**: Optimize workflows and automation
- **Examples**: Add or improve usage examples

### Workflow

1. Create a new branch from `main`:
   ```bash
   git checkout -b <type>/<short-description>   # e.g. feat/add-bucket-policy
   ```

2. Make your changes following our [coding standards](#coding-standards)

3. Test your changes locally:
   ```bash
   make all
   ```

4. Commit your changes using [Conventional Commits](https://www.conventionalcommits.org/):
   ```bash
   git commit -m "feat: add bucket policy support"
   ```

5. Push to your fork and submit a pull request

## Coding Standards

### Terraform Best Practices

- Run `terraform fmt` before committing
- Type all variables and document every variable and output
- Pin module sources and provider versions
- Each capability is a standalone submodule under `modules/<name>/` with `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, `README.md` and `tests/`. There is no root module.
- Follow the [terraform-aws-modules](https://github.com/terraform-aws-modules) interface conventions:
  - `create`, `region` and `tags` come first in `variables.tf`, then one `# ####` banner section per resource
  - A `create_<resource>` toggle per optional resource, and `<resource>_tags` for per-resource tags
  - Mirror provider argument names in inputs; default optional arguments to `null` so the provider default applies
  - Name the primary resource `this`; set `region = var.region` on every regional resource
  - Wrap indexed outputs in `try(..., null)`
- Set each submodule's `aws` provider floor to the oldest release that has every argument it uses
- Never hard-code model IDs or regional ARNs as defaults; look them up or take them as inputs
- Follow the [Terraform style conventions](https://developer.hashicorp.com/terraform/language/syntax/style)

### Makefile Conventions

- Use descriptive target names
- Add comments for complex targets
- Include help text using `## Help text` format
- Maintain consistent formatting and indentation

### GitHub Actions Workflows

- Use specific action versions (avoid `@latest` or `@master`)
- Include descriptive job and step names
- Use caching where appropriate

## Testing

### Local Testing

Before submitting a PR, ensure:

1. **Linting passes** (`terraform fmt`, tflint, yamllint, actionlint, zizmor):
   ```bash
   make lint
   ```

2. **Generated docs are up to date:**
   ```bash
   make docs
   ```

3. **The wrappers are current,** if you changed a submodule input (inside `make dev`):
   ```bash
   make wrappers
   ```

4. **Every submodule validates and its tests pass, and every example validates:**
   ```bash
   make test
   make validate/examples
   ```

5. **Optionally, the security scan passes:**
   ```bash
   make lint/security
   ```

`make all` runs steps 1, 2 and 4, using `make docs/check` to verify the docs instead of regenerating them.

Mocked tests cannot catch errors that only the Bedrock API reports. Before a release, run
`terraform plan` for each example against a real account.

### CI/CD Testing

All pull requests automatically run:
- yamllint, actionlint and zizmor on YAML and workflows
- A trivy scan for Terraform misconfigurations
- `terraform fmt`, `terraform validate` and tflint on each submodule, example and wrapper
- `terraform test` on each submodule
- A `terraform-docs` output check on each submodule
- A check that the generated wrappers are current
- Validation and tests on the minimum supported Terraform version (`1.9.0`) as well as the version in the tooling image
- A Conventional Commits check on the PR title

## Pull Request Process

1. **Before submitting:**
   - Ensure your code follows the coding standards
   - Test your changes locally
   - Update documentation if needed

2. **PR Title and Description:**
   - Use a [Conventional Commits](https://www.conventionalcommits.org/) title (e.g. `feat: add bucket policy support`). CI checks it.
   - Follow the PR template structure (what, why, references)
   - Link related issues using `closes #123` or `relates to #456`

3. **PR Checklist:**
   - [ ] My code follows the project's style guidelines
   - [ ] I have tested my changes locally
   - [ ] I have updated documentation if needed
   - [ ] All CI checks are passing

4. **Review Process:**
   - Maintainers will review your PR
   - Address any feedback or requested changes
   - Once approved, a maintainer will merge your PR

## Reporting Issues

### Bug Reports

Use the [Bug Report template](https://github.com/hansohn/terraform-aws-bedrock/issues/new?template=bug-report.yml) and include:
- Clear description of the issue
- Steps to reproduce
- Expected vs actual behavior
- Environment details (OS, Terraform version)
- Relevant logs or error messages

### Feature Requests

Use the [Feature Request template](https://github.com/hansohn/terraform-aws-bedrock/issues/new?template=feature-request.yml) and describe:
- The problem or use case
- Proposed solution
- Alternative approaches considered
- Additional context or examples

### Support Requests

Use the [Support Request template](https://github.com/hansohn/terraform-aws-bedrock/issues/new?template=support-request.yml) for:
- Questions about usage
- Help with configuration
- General inquiries

## Security

If you discover a security vulnerability, please follow our [Security Policy](https://github.com/hansohn/.github/blob/HEAD/SECURITY.md) and report it to [security@hansohn.io](mailto:security@hansohn.io). Do not create a public issue.

## License

By contributing to this project, you agree that your contributions will be licensed under the same license as the project (see [LICENSE](../LICENSE)).

## Questions?

- Open a [Support Request](https://github.com/hansohn/terraform-aws-bedrock/issues/new?template=support-request.yml)
- Check existing [Issues](https://github.com/hansohn/terraform-aws-bedrock/issues)
- Review the [README](../README.md)

Thank you for contributing! 🎉
