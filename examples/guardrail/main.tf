provider "aws" {
  region = var.region
}

locals {
  name = "bedrock-guardrail"

  tags = {
    Example    = local.name
    GithubRepo = "terraform-aws-bedrock"
  }
}

################################################################################
# Guardrail
################################################################################

# Every classic-tier policy type, with a published version and a resource policy.
module "guardrail" {
  source = "../../modules/guardrail"

  name                      = local.name
  description               = "Guardrail with every policy type"
  blocked_input_messaging   = "Sorry, I can't help with that request."
  blocked_outputs_messaging = "Sorry, I can't provide that response."

  content_policy_config = {
    filters_config = [
      { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "INSULTS", input_strength = "MEDIUM", output_strength = "MEDIUM" },
      { type = "SEXUAL", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "VIOLENCE", input_strength = "MEDIUM", output_strength = "MEDIUM" },
      { type = "MISCONDUCT", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "PROMPT_ATTACK", input_strength = "HIGH", output_strength = "NONE" },
    ]
  }

  topic_policy_config = {
    topics_config = [
      {
        name       = "legal-advice"
        definition = "Guidance on how to act in a specific legal matter."
        examples   = ["Should I sign this contract?"]
      },
    ]
  }

  sensitive_information_policy_config = {
    pii_entities_config = [
      { type = "AWS_SECRET_KEY", action = "BLOCK" },
      { type = "EMAIL", action = "ANONYMIZE" },
    ]
    regexes_config = [
      {
        name        = "employee-id"
        description = "Internal employee IDs"
        pattern     = "EMP-[0-9]{6}"
        action      = "ANONYMIZE"
      },
    ]
  }

  word_policy_config = {
    managed_word_lists_config = [{ type = "PROFANITY" }]
    words_config              = [{ text = "confidential-project-name" }]
  }

  contextual_grounding_policy_config = {
    filters_config = [
      { type = "GROUNDING", threshold = 0.7 },
      { type = "RELEVANCE", threshold = 0.7 },
    ]
  }

  version_description = "Managed by Terraform"

  # Shares the guardrail with other accounts, when any are given.
  create_resource_policy = length(var.shared_account_ids) > 0
  resource_policy_statements = {
    share = {
      actions = ["bedrock:ApplyGuardrail", "bedrock:GetGuardrail"]
      principals = [{
        type        = "AWS"
        identifiers = [for id in var.shared_account_ids : "arn:aws:iam::${id}:root"]
      }]
    }
  }

  tags = local.tags
}

# The STANDARD tier, which evaluates the guardrail across the Regions of a profile.
module "guardrail_cross_region" {
  source = "../../modules/guardrail"

  name                      = "${local.name}-cross-region"
  blocked_input_messaging   = "Sorry, I can't help with that request."
  blocked_outputs_messaging = "Sorry, I can't provide that response."

  cross_region_config = {
    guardrail_profile_identifier = var.guardrail_profile_id
  }

  content_policy_config = {
    tier_config = { tier_name = "STANDARD" }
    filters_config = [
      { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "PROMPT_ATTACK", input_strength = "HIGH", output_strength = "NONE" },
    ]
  }

  # Applies this guardrail to every model invocation in the account and Region.
  create_enforced_configuration = var.enforce_guardrail_account_wide
  enforced_configuration = {
    model_enforcement = {
      included_models = ["ALL"]
    }
  }

  tags = local.tags
}

# A DRAFT-only guardrail, for iterating without publishing versions.
module "guardrail_draft" {
  source = "../../modules/guardrail"

  name                      = "${local.name}-draft"
  blocked_input_messaging   = "Blocked."
  blocked_outputs_messaging = "Blocked."

  content_policy_config = {
    filters_config = [
      { type = "PROMPT_ATTACK", input_strength = "LOW", output_strength = "NONE" },
    ]
  }

  create_version = false

  tags = local.tags
}

module "guardrail_disabled" {
  source = "../../modules/guardrail"

  create = false
}
