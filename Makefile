MAKEFLAGS += --warn-undefined-variables
SHELL := bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := all
.DELETE_ON_ERROR:
.SUFFIXES:

# include makefiles
export SELF ?= $(MAKE)
PROJECT_PATH ?= $(shell pwd)
include $(PROJECT_PATH)/Makefile.*

# main
export UNAME_S ?= $(shell uname -s)

export AWS_PROFILE ?= unknown
export AWS_DEFAULT_REGION ?= us-west-2
export REPO_NAME := $(shell basename ${PWD})

MODULE_DIRS  := $(patsubst %/,%,$(sort $(dir $(wildcard modules/*/versions.tf))))
EXAMPLE_DIRS := $(patsubst %/,%,$(sort $(dir $(wildcard examples/*/versions.tf))))

DOCKER_IMAGE ?= hansohn/terraform-aws
DOCKER_TAG   ?= latest
DOCKER_PULL  ?= always

DOCKER_ARGS ?=
DOCKER_ARGS += --interactive
DOCKER_ARGS += --tty
DOCKER_ARGS += --rm
DOCKER_ARGS += --env AWS_PROFILE --env AWS_DEFAULT_REGION
DOCKER_ARGS += --env REPO_NAME
# Git rejects the mounted repo when root does not own it, and pre-commit needs Git.
DOCKER_ARGS += --env GIT_CONFIG_COUNT=1 --env GIT_CONFIG_KEY_0=safe.directory --env GIT_CONFIG_VALUE_0=/app
DOCKER_ARGS += --workdir /app
DOCKER_ARGS += --volume ${PWD}:/app
DOCKER_ARGS += --volume ${HOME}/.aws:/root/.aws
DOCKER_ARGS += --volume ${HOME}/.ssh/known_hosts:/root/.ssh/known_hosts
DOCKER_ARGS += --volume ${HOME}/.gitconfig:/root/.gitconfig:ro
DOCKER_ARGS += --pull $(DOCKER_PULL)

SSH_AUTH_SOCK_MAGIC_PATH := /run/host-services/ssh-auth.sock
ifeq ($(UNAME_S),Darwin)
DOCKER_ARGS += --env SSH_AUTH_SOCK=$(SSH_AUTH_SOCK_MAGIC_PATH)
DOCKER_ARGS += --volume $(SSH_AUTH_SOCK_MAGIC_PATH):$(SSH_AUTH_SOCK_MAGIC_PATH)
endif


# Check if Docker daemon is running
docker/check:
	@docker info > /dev/null 2>&1 || (echo "[ERROR] Docker daemon is not running." && exit 1)
.PHONY: docker/check

## Open a Docker shell with all tools preinstalled
dev: ENTRYPOINT ?= bash

dev: docker/check
	docker run \
		$(DOCKER_ARGS) \
		$(DOCKER_IMAGE):$(DOCKER_TAG) \
		$(ENTRYPOINT)

.PHONY: dev

#-------------------------------------------------------------------------------
# lint
#-------------------------------------------------------------------------------

## Lint YAML files
lint/yaml:
	@command -v yamllint > /dev/null 2>&1 || (echo "[ERROR] yamllint is not installed." && exit 1)
	@echo "[INFO] Linting YAML files in '$(REPO_NAME)'."
	@yamllint --strict .
.PHONY: lint/yaml

## Lint and audit GitHub Actions workflows
lint/actions:
	@command -v actionlint > /dev/null 2>&1 || (echo "[ERROR] actionlint is not installed." && exit 1)
	@command -v zizmor > /dev/null 2>&1 || (echo "[ERROR] zizmor is not installed." && exit 1)
	@echo "[INFO] Linting GitHub Actions workflows in '$(REPO_NAME)'."
	@actionlint
	@echo "[INFO] Auditing GitHub Actions workflows in '$(REPO_NAME)'."
	@zizmor .
.PHONY: lint/actions

## Check Terraform formatting and run tflint
lint/terraform:
	@command -v terraform > /dev/null 2>&1 || (echo "[ERROR] terraform is not installed." && exit 1)
	@command -v tflint > /dev/null 2>&1 || (echo "[ERROR] tflint is not installed." && exit 1)
	@echo "[INFO] Checking Terraform formatting in '$(REPO_NAME)'."
	@terraform fmt -check -recursive
	@echo "[INFO] Running tflint in '$(REPO_NAME)'."
	@tflint --init > /dev/null
	@tflint --recursive
.PHONY: lint/terraform

## Scan Terraform for misconfigurations
lint/security:
	@command -v trivy > /dev/null 2>&1 || (echo "[ERROR] trivy is not installed." && exit 1)
	@echo "[INFO] Scanning Terraform in '$(REPO_NAME)'."
	@trivy config --exit-code 1 --severity HIGH,CRITICAL .
.PHONY: lint/security

## Run all linters
lint: lint/yaml lint/actions lint/terraform
.PHONY: lint

#-------------------------------------------------------------------------------
# docs
#-------------------------------------------------------------------------------

## Generate the terraform-docs section of every submodule README
docs:
	@command -v terraform-docs > /dev/null 2>&1 || (echo "[ERROR] terraform-docs is not installed." && exit 1)
	@set -e; for dir in $(MODULE_DIRS); do \
		echo "[INFO] Generating docs for '$$dir'."; \
		terraform-docs --config "$(PROJECT_PATH)/.terraform-docs.yml" markdown table --output-file README.md --output-mode inject "$$dir"; \
	done
.PHONY: docs

## Check that every submodule README terraform-docs section is current
docs/check:
	@command -v terraform-docs > /dev/null 2>&1 || (echo "[ERROR] terraform-docs is not installed." && exit 1)
	@set -e; for dir in $(MODULE_DIRS); do \
		echo "[INFO] Checking docs for '$$dir'."; \
		terraform-docs --config "$(PROJECT_PATH)/.terraform-docs.yml" markdown table --output-check --output-file README.md --output-mode inject "$$dir"; \
	done
.PHONY: docs/check

#-------------------------------------------------------------------------------
# wrappers
#-------------------------------------------------------------------------------

## Generate the wrapper of every submodule
wrappers:
	@command -v pre-commit > /dev/null 2>&1 || (echo "[ERROR] pre-commit is not installed." && exit 1)
	@command -v hcledit > /dev/null 2>&1 || (echo "[ERROR] hcledit is not installed." && exit 1)
	@echo "[INFO] Generating wrappers in '$(REPO_NAME)'."
	@# pre-commit also fails when a hook changes a file, which is the purpose here.
	@if ! out="$$(pre-commit run terraform_wrapper_module_for_each --all-files --hook-stage manual 2>&1)"; then \
		if ! grep -q 'files were modified by this hook' <<< "$$out" || grep -q '^- exit code:' <<< "$$out"; then \
			echo "$$out"; echo "[ERROR] The wrapper hook failed."; exit 1; \
		fi; \
	fi
	@# The hook template has an S3 example and assumes that the default branch is master.
	@perl -0pi -e 's/\n+## Example: Manage multiple S3 buckets.*\z/\n/s; s/\?ref=master"/?ref=main"/g' wrappers/*/README.md
.PHONY: wrappers

## Check that every wrapper is current
wrappers/check:
	@set -e; before="$$(mktemp -d)"; trap 'rm -rf "$$before"' EXIT; \
	cp -R wrappers "$$before/"; \
	$(MAKE) --no-print-directory wrappers; \
	if ! diff -r -x .terraform -x .terraform.lock.hcl "$$before/wrappers" wrappers; then \
		echo "[ERROR] The wrappers were not current. Commit the regenerated files."; exit 1; \
	fi
.PHONY: wrappers/check

#-------------------------------------------------------------------------------
# test
#-------------------------------------------------------------------------------

## Validate every submodule and run its terraform tests
test:
	@command -v terraform > /dev/null 2>&1 || (echo "[ERROR] terraform is not installed." && exit 1)
	@set -e; for dir in $(MODULE_DIRS); do \
		echo "[INFO] Testing '$$dir'."; \
		terraform -chdir="$$dir" init -backend=false -input=false > /dev/null; \
		terraform -chdir="$$dir" validate; \
		if [ -d "$$dir/tests" ]; then terraform -chdir="$$dir" test; fi; \
	done
.PHONY: test

## Validate every example and run its mocked tests (downloads registry modules)
validate/examples:
	@command -v terraform > /dev/null 2>&1 || (echo "[ERROR] terraform is not installed." && exit 1)
	@set -e; for dir in $(EXAMPLE_DIRS); do \
		echo "[INFO] Validating '$$dir'."; \
		terraform -chdir="$$dir" init -backend=false -input=false > /dev/null; \
		terraform -chdir="$$dir" validate; \
		if [ -d "$$dir/tests" ]; then terraform -chdir="$$dir" test; fi; \
	done
.PHONY: validate/examples

## Run all linters, the docs check, tests and example validation
all: lint docs/check test validate/examples
.PHONY: all

#-------------------------------------------------------------------------------
# clean
#-------------------------------------------------------------------------------

CLEAN_DIRS  += .terraform
CLEAN_FILES += .terraform.lock.hcl terraform.plan
$(CLEAN_DIRS):
	find . -type d -name $@ -prune -exec rm -rf {} \;
$(CLEAN_FILES):
	find . -type f -name $@ -exec rm -f {} \;

## Clean everything
clean: $(CLEAN_DIRS) $(CLEAN_FILES)
.PHONY: clean $(CLEAN_DIRS) $(CLEAN_FILES)
