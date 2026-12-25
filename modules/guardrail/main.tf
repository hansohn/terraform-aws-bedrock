data "aws_partition" "current" {
  count = local.expand_guardrail_profile ? 1 : 0
}

data "aws_caller_identity" "current" {
  count = local.expand_guardrail_profile ? 1 : 0
}

data "aws_region" "current" {
  count = local.expand_guardrail_profile ? 1 : 0

  region = var.region
}

locals {
  # A guardrail profile ID such as `us.guardrail.v1:0` is expanded to the ARN the API expects.
  guardrail_profile_identifier = var.cross_region_config != null ? var.cross_region_config.guardrail_profile_identifier : null
  expand_guardrail_profile     = var.create && local.guardrail_profile_identifier != null && !startswith(coalesce(local.guardrail_profile_identifier, "arn:"), "arn:")

  guardrail_profile_arn = local.expand_guardrail_profile ? format(
    "arn:%s:bedrock:%s:%s:guardrail-profile/%s",
    data.aws_partition.current[0].partition,
    data.aws_region.current[0].region,
    data.aws_caller_identity.current[0].account_id,
    local.guardrail_profile_identifier,
  ) : local.guardrail_profile_identifier
}

################################################################################
# Guardrail
################################################################################

resource "aws_bedrock_guardrail" "this" {
  count = var.create ? 1 : 0

  region = var.region

  name                      = var.name
  description               = var.description
  blocked_input_messaging   = var.blocked_input_messaging
  blocked_outputs_messaging = var.blocked_outputs_messaging
  kms_key_arn               = var.kms_key_arn

  dynamic "content_policy_config" {
    for_each = var.content_policy_config != null ? [var.content_policy_config] : []

    content {
      tier_config = content_policy_config.value.tier_config != null ? [content_policy_config.value.tier_config] : null

      dynamic "filters_config" {
        for_each = content_policy_config.value.filters_config

        content {
          type              = filters_config.value.type
          input_strength    = filters_config.value.input_strength
          output_strength   = filters_config.value.output_strength
          input_action      = filters_config.value.input_action
          input_enabled     = filters_config.value.input_enabled
          input_modalities  = filters_config.value.input_modalities
          output_action     = filters_config.value.output_action
          output_enabled    = filters_config.value.output_enabled
          output_modalities = filters_config.value.output_modalities
        }
      }
    }
  }

  dynamic "contextual_grounding_policy_config" {
    for_each = var.contextual_grounding_policy_config != null ? [var.contextual_grounding_policy_config] : []

    content {
      dynamic "filters_config" {
        for_each = contextual_grounding_policy_config.value.filters_config

        content {
          type      = filters_config.value.type
          threshold = filters_config.value.threshold
        }
      }
    }
  }

  dynamic "cross_region_config" {
    for_each = local.guardrail_profile_arn != null ? [local.guardrail_profile_arn] : []

    content {
      guardrail_profile_identifier = cross_region_config.value
    }
  }

  dynamic "sensitive_information_policy_config" {
    for_each = var.sensitive_information_policy_config != null ? [var.sensitive_information_policy_config] : []

    content {
      dynamic "pii_entities_config" {
        for_each = sensitive_information_policy_config.value.pii_entities_config

        content {
          type           = pii_entities_config.value.type
          action         = pii_entities_config.value.action
          input_action   = pii_entities_config.value.input_action
          input_enabled  = pii_entities_config.value.input_enabled
          output_action  = pii_entities_config.value.output_action
          output_enabled = pii_entities_config.value.output_enabled
        }
      }

      dynamic "regexes_config" {
        for_each = sensitive_information_policy_config.value.regexes_config

        content {
          name           = regexes_config.value.name
          pattern        = regexes_config.value.pattern
          action         = regexes_config.value.action
          description    = regexes_config.value.description
          input_action   = regexes_config.value.input_action
          input_enabled  = regexes_config.value.input_enabled
          output_action  = regexes_config.value.output_action
          output_enabled = regexes_config.value.output_enabled
        }
      }
    }
  }

  dynamic "topic_policy_config" {
    for_each = var.topic_policy_config != null ? [var.topic_policy_config] : []

    content {
      tier_config = topic_policy_config.value.tier_config != null ? [topic_policy_config.value.tier_config] : null

      dynamic "topics_config" {
        for_each = topic_policy_config.value.topics_config

        content {
          name       = topics_config.value.name
          definition = topics_config.value.definition
          examples   = topics_config.value.examples
          type       = topics_config.value.type
        }
      }
    }
  }

  dynamic "word_policy_config" {
    for_each = var.word_policy_config != null ? [var.word_policy_config] : []

    content {
      dynamic "managed_word_lists_config" {
        for_each = word_policy_config.value.managed_word_lists_config

        content {
          type           = managed_word_lists_config.value.type
          input_action   = managed_word_lists_config.value.input_action
          input_enabled  = managed_word_lists_config.value.input_enabled
          output_action  = managed_word_lists_config.value.output_action
          output_enabled = managed_word_lists_config.value.output_enabled
        }
      }

      dynamic "words_config" {
        for_each = word_policy_config.value.words_config

        content {
          text           = words_config.value.text
          input_action   = words_config.value.input_action
          input_enabled  = words_config.value.input_enabled
          output_action  = words_config.value.output_action
          output_enabled = words_config.value.output_enabled
        }
      }
    }
  }

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []

    content {
      create = timeouts.value.create
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }

  tags = var.tags
}

################################################################################
# Guardrail Version
################################################################################

resource "terraform_data" "draft" {
  count = var.create && var.create_version ? 1 : 0

  # Hash of every input that changes the guardrail's DRAFT. Tags are left out on
  # purpose, so a tag-only change does not publish a version and delete an old one.
  input = sha256(jsonencode({
    name                                = var.name
    description                         = var.description
    blocked_input_messaging             = var.blocked_input_messaging
    blocked_outputs_messaging           = var.blocked_outputs_messaging
    kms_key_arn                         = var.kms_key_arn
    content_policy_config               = var.content_policy_config
    contextual_grounding_policy_config  = var.contextual_grounding_policy_config
    cross_region_config                 = var.cross_region_config
    sensitive_information_policy_config = var.sensitive_information_policy_config
    topic_policy_config                 = var.topic_policy_config
    word_policy_config                  = var.word_policy_config
  }))
}

resource "aws_bedrock_guardrail_version" "this" {
  count = var.create && var.create_version ? 1 : 0

  region = var.region

  guardrail_arn = aws_bedrock_guardrail.this[0].guardrail_arn
  description   = var.version_description
  skip_destroy  = var.version_skip_destroy

  lifecycle {
    # Publish a new version whenever the guardrail's DRAFT changes. Creating the new
    # version first keeps the enforced configuration pointing at a live version.
    create_before_destroy = true
    replace_triggered_by  = [terraform_data.draft[0]]
  }
}

################################################################################
# Resource Policy
################################################################################

data "aws_iam_policy_document" "resource_policy" {
  count = var.create && var.create_resource_policy ? 1 : 0

  source_policy_documents   = var.source_resource_policy_documents
  override_policy_documents = var.override_resource_policy_documents

  dynamic "statement" {
    for_each = var.resource_policy_statements != null ? var.resource_policy_statements : {}

    content {
      sid           = try(coalesce(statement.value.sid, statement.key))
      actions       = statement.value.actions
      not_actions   = statement.value.not_actions
      effect        = statement.value.effect
      resources     = statement.value.resources != null ? statement.value.resources : [aws_bedrock_guardrail.this[0].guardrail_arn]
      not_resources = statement.value.not_resources

      dynamic "principals" {
        for_each = statement.value.principals != null ? statement.value.principals : []

        content {
          type        = principals.value.type
          identifiers = principals.value.identifiers
        }
      }

      dynamic "not_principals" {
        for_each = statement.value.not_principals != null ? statement.value.not_principals : []

        content {
          type        = not_principals.value.type
          identifiers = not_principals.value.identifiers
        }
      }

      dynamic "condition" {
        for_each = statement.value.condition != null ? statement.value.condition : []

        content {
          test     = condition.value.test
          values   = condition.value.values
          variable = condition.value.variable
        }
      }
    }
  }
}

resource "aws_bedrock_guardrail_resource_policy" "this" {
  count = var.create && var.create_resource_policy ? 1 : 0

  region = var.region

  resource_arn = aws_bedrock_guardrail.this[0].guardrail_arn
  policy       = data.aws_iam_policy_document.resource_policy[0].json

  lifecycle {
    precondition {
      condition     = contains(keys(jsondecode(data.aws_iam_policy_document.resource_policy[0].json)), "Statement")
      error_message = "`create_resource_policy` requires at least one statement. Set `resource_policy_statements`, `source_resource_policy_documents` or `override_resource_policy_documents`."
    }
  }
}

################################################################################
# Enforced Guardrail Configuration
################################################################################

resource "aws_bedrock_enforced_guardrail_configuration" "this" {
  count = var.create && var.create_version && var.create_enforced_configuration ? 1 : 0

  region = var.region

  guardrail_arn     = aws_bedrock_guardrail.this[0].guardrail_arn
  guardrail_version = aws_bedrock_guardrail_version.this[0].version

  dynamic "model_enforcement" {
    for_each = var.enforced_configuration.model_enforcement != null ? [var.enforced_configuration.model_enforcement] : []

    content {
      included_models = model_enforcement.value.included_models
      excluded_models = model_enforcement.value.excluded_models
    }
  }

  dynamic "selective_content_guarding" {
    for_each = var.enforced_configuration.selective_content_guarding != null ? [var.enforced_configuration.selective_content_guarding] : []

    content {
      messages = selective_content_guarding.value.messages
      system   = selective_content_guarding.value.system
    }
  }
}
