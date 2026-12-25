data "aws_partition" "current" {
  count = var.create ? 1 : 0
}

locals {
  partition = try(data.aws_partition.current[0].partition, "")

  # An ID (anything that is not an ARN) names a system-defined inference profile.
  lookup_copy_from = var.create && var.copy_from != null && !startswith(coalesce(var.copy_from, "arn:"), "arn:")
}

data "aws_bedrock_inference_profile" "copy_from" {
  count = local.lookup_copy_from ? 1 : 0

  region = var.region

  inference_profile_id = var.copy_from
}

################################################################################
# Inference Profile
################################################################################

resource "aws_bedrock_inference_profile" "this" {
  count = var.create ? 1 : 0

  region = var.region

  name        = var.name
  description = var.description

  model_source {
    copy_from = local.lookup_copy_from ? data.aws_bedrock_inference_profile.copy_from[0].inference_profile_arn : var.copy_from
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
# Consumer Policy
################################################################################

locals {
  profile_arn = try(aws_bedrock_inference_profile.this[0].arn, "")

  # The profile lists one foundation model ARN per Region it routes to. Granting the model
  # in every Region (`*`, which also matches the Region-less ARN global profiles use) is
  # safe because the statement only applies through this profile.
  model_ids = distinct([
    for model in try(aws_bedrock_inference_profile.this[0].models, []) : regex("foundation-model/(.+)$", model.model_arn)[0]
  ])
  model_arns = [for id in local.model_ids : "arn:${local.partition}:bedrock:*::foundation-model/${id}"]

  # Presence is decided by null checks on the input, which stay known at plan time even
  # when the guardrail ARN or version come from a guardrail created in the same apply.
  require_guardrail = var.consumer_policy_guardrail != null
  # `bedrock:GuardrailIdentifier` is the unqualified ARN for the DRAFT version and
  # `<arn>:<version>` for a published version.
  guardrail_identifier = local.require_guardrail ? (
    coalesce(var.consumer_policy_guardrail.version, "DRAFT") == "DRAFT" ? var.consumer_policy_guardrail.arn : "${var.consumer_policy_guardrail.arn}:${var.consumer_policy_guardrail.version}"
  ) : null
  # A conditional, because Terraform before 1.12 evaluates both sides of `&&`.
  guardrail_kms_key = local.require_guardrail ? var.consumer_policy_guardrail.kms_key_arn != null : false

  # Cross-Region guardrails also need ApplyGuardrail on the guardrail profile in every
  # destination Region, so the Region in the profile ARN becomes `*`.
  guardrail_profile_arns = local.require_guardrail ? (
    var.consumer_policy_guardrail.profile_arn != null ? [
      replace(var.consumer_policy_guardrail.profile_arn, "/^(arn:[^:]+:bedrock:)[^:]*(:.*)$/", "$1*$2")
    ] : []
  ) : []

  guardrail_conditions = local.require_guardrail ? [
    {
      test     = "StringEquals"
      variable = "bedrock:GuardrailIdentifier"
      values   = [local.guardrail_identifier]
    },
  ] : []
}

data "aws_iam_policy_document" "consumer" {
  count = var.create ? 1 : 0

  source_policy_documents   = var.source_consumer_policy_documents
  override_policy_documents = var.override_consumer_policy_documents

  statement {
    sid       = "InvokeInferenceProfile"
    actions   = var.consumer_policy_actions
    resources = [local.profile_arn]

    dynamic "condition" {
      for_each = local.guardrail_conditions

      content {
        test     = condition.value.test
        variable = condition.value.variable
        values   = condition.value.values
      }
    }
  }

  statement {
    sid       = "InvokeFoundationModelsThroughProfile"
    actions   = var.consumer_policy_actions
    resources = local.model_arns

    condition {
      test     = "StringEquals"
      variable = "bedrock:InferenceProfileArn"
      values   = [local.profile_arn]
    }

    dynamic "condition" {
      for_each = local.guardrail_conditions

      content {
        test     = condition.value.test
        variable = condition.value.variable
        values   = condition.value.values
      }
    }
  }

  # The Deny statements only apply through this profile, so they do not block other
  # profiles (with other guardrails) that route to the same foundation models.
  dynamic "statement" {
    for_each = local.require_guardrail ? [local.guardrail_identifier] : []

    content {
      sid       = "DenyProfileWithoutGuardrail"
      effect    = "Deny"
      actions   = var.consumer_policy_actions
      resources = [local.profile_arn]

      condition {
        test     = "StringNotEquals"
        variable = "bedrock:GuardrailIdentifier"
        values   = [statement.value]
      }
    }
  }

  dynamic "statement" {
    for_each = local.require_guardrail ? [local.guardrail_identifier] : []

    content {
      sid       = "DenyModelsWithoutGuardrail"
      effect    = "Deny"
      actions   = var.consumer_policy_actions
      resources = local.model_arns

      condition {
        test     = "StringEquals"
        variable = "bedrock:InferenceProfileArn"
        values   = [local.profile_arn]
      }

      condition {
        test     = "StringNotEquals"
        variable = "bedrock:GuardrailIdentifier"
        values   = [statement.value]
      }
    }
  }

  dynamic "statement" {
    for_each = local.require_guardrail ? [var.consumer_policy_guardrail.arn] : []

    content {
      sid       = "ApplyGuardrail"
      actions   = ["bedrock:ApplyGuardrail"]
      resources = concat([statement.value], local.guardrail_profile_arns)
    }
  }

  # A guardrail encrypted with a customer managed key can only be applied by callers
  # that can decrypt it.
  dynamic "statement" {
    for_each = local.guardrail_kms_key ? [var.consumer_policy_guardrail.kms_key_arn] : []

    content {
      sid       = "DecryptGuardrail"
      actions   = ["kms:Decrypt"]
      resources = [statement.value]
    }
  }
}

resource "aws_iam_policy" "consumer" {
  count = var.create && var.create_consumer_policy ? 1 : 0

  name        = var.consumer_policy_use_name_prefix ? null : coalesce(var.consumer_policy_name, var.name)
  name_prefix = var.consumer_policy_use_name_prefix ? "${coalesce(var.consumer_policy_name, var.name)}-" : null
  path        = var.consumer_policy_path
  description = coalesce(var.consumer_policy_description, "Invoke Bedrock models through the ${var.name} inference profile")
  policy      = data.aws_iam_policy_document.consumer[0].json

  tags = merge(var.tags, var.consumer_policy_tags)
}
