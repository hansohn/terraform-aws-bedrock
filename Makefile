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

DOCKER_IMAGE ?= hansohn/terraform-aws
DOCKER_TAG   ?= latest
DOCKER_PULL  ?= always

DOCKER_ARGS ?=
DOCKER_ARGS += --interactive
DOCKER_ARGS += --tty
DOCKER_ARGS += --rm
DOCKER_ARGS += --env AWS_PROFILE --env AWS_DEFAULT_REGION
DOCKER_ARGS += --env REPO_NAME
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


## Open a Docker shell with all tools preinstalled
dev: ENTRYPOINT ?= bash

dev:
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

## Generate the terraform-docs section of the README
docs:
	@command -v terraform-docs > /dev/null 2>&1 || (echo "[ERROR] terraform-docs is not installed." && exit 1)
	@terraform-docs markdown table --output-file README.md --output-mode inject .
.PHONY: docs

## Check that the README terraform-docs section is current
docs/check:
	@command -v terraform-docs > /dev/null 2>&1 || (echo "[ERROR] terraform-docs is not installed." && exit 1)
	@terraform-docs markdown table --output-check --output-file README.md --output-mode inject .
.PHONY: docs/check

#-------------------------------------------------------------------------------
# test
#-------------------------------------------------------------------------------

## Validate the module and run terraform test
test:
	@command -v terraform > /dev/null 2>&1 || (echo "[ERROR] terraform is not installed." && exit 1)
	@echo "[INFO] Testing '$(REPO_NAME)'."
	@terraform init -backend=false -input=false > /dev/null
	@terraform validate
	@terraform test
.PHONY: test

## Run all linters, the docs check and tests
all: lint docs/check test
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
