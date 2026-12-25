variable "create" {
  description = "Determines whether resources will be created (affects all resources)"
  type        = bool
  default     = true
}

variable "region" {
  description = "Region where the resource(s) will be managed. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

variable "tags" {
  description = "A map of tags to add to all resources"
  type        = map(string)
  default     = {}
}

################################################################################
# Guardrail
################################################################################

variable "name" {
  description = "Name of the guardrail"
  type        = string
  default     = null

  validation {
    condition     = !var.create || var.name != null
    error_message = "`name` is required when `create` is `true`."
  }
}

variable "description" {
  description = "Description of the guardrail"
  type        = string
  default     = null
}

variable "blocked_input_messaging" {
  description = "Message to return when the guardrail blocks a prompt"
  type        = string
  default     = null

  validation {
    condition     = !var.create || var.blocked_input_messaging != null
    error_message = "`blocked_input_messaging` is required when `create` is `true`."
  }
}

variable "blocked_outputs_messaging" {
  description = "Message to return when the guardrail blocks a model response"
  type        = string
  default     = null

  validation {
    condition     = !var.create || var.blocked_outputs_messaging != null
    error_message = "`blocked_outputs_messaging` is required when `create` is `true`."
  }
}

variable "kms_key_arn" {
  description = "ARN of the customer managed KMS key used to encrypt the guardrail at rest. Defaults to an AWS owned key"
  type        = string
  default     = null
}

variable "content_policy_config" {
  description = "Content filters for harmful categories (`HATE`, `INSULTS`, `SEXUAL`, `VIOLENCE`, `MISCONDUCT`, `PROMPT_ATTACK`) and the content policy tier (`CLASSIC` or `STANDARD`)"
  type = object({
    filters_config = optional(list(object({
      type              = string
      input_strength    = string
      output_strength   = string
      input_action      = optional(string)
      input_enabled     = optional(bool)
      input_modalities  = optional(list(string))
      output_action     = optional(string)
      output_enabled    = optional(bool)
      output_modalities = optional(list(string))
    })), [])
    tier_config = optional(object({
      tier_name = string
    }))
  })
  default = null
}

variable "contextual_grounding_policy_config" {
  description = "Contextual grounding filters (`GROUNDING`, `RELEVANCE`) and their thresholds, for detecting hallucinated or irrelevant responses"
  type = object({
    filters_config = list(object({
      type      = string
      threshold = number
    }))
  })
  default = null
}

variable "cross_region_config" {
  description = "Cross-Region inference for the guardrail, which the `STANDARD` tier requires. `guardrail_profile_identifier` takes a guardrail profile ARN or ID (for example `us.guardrail.v1:0`); an ID is expanded to an ARN in the guardrail's Region. The value must be known at plan time"
  type = object({
    guardrail_profile_identifier = string
  })
  default = null

  validation {
    condition = var.cross_region_config != null || !anytrue([
      try(var.content_policy_config.tier_config.tier_name == "STANDARD", false),
      try(var.topic_policy_config.tier_config.tier_name == "STANDARD", false),
    ])
    error_message = "The `STANDARD` tier requires `cross_region_config`."
  }
}

variable "sensitive_information_policy_config" {
  description = "PII entity and custom regex filters, each with an action of `BLOCK`, `ANONYMIZE` or `NONE`"
  type = object({
    pii_entities_config = optional(list(object({
      type           = string
      action         = string
      input_action   = optional(string)
      input_enabled  = optional(bool)
      output_action  = optional(string)
      output_enabled = optional(bool)
    })), [])
    regexes_config = optional(list(object({
      name           = string
      pattern        = string
      action         = string
      description    = optional(string)
      input_action   = optional(string)
      input_enabled  = optional(bool)
      output_action  = optional(string)
      output_enabled = optional(bool)
    })), [])
  })
  default = null
}

variable "topic_policy_config" {
  description = "Denied topics and the topic policy tier (`CLASSIC` or `STANDARD`)"
  type = object({
    topics_config = list(object({
      name       = string
      definition = string
      examples   = optional(list(string))
      type       = optional(string, "DENY")
    }))
    tier_config = optional(object({
      tier_name = string
    }))
  })
  default = null
}

variable "word_policy_config" {
  description = "Custom blocked words and managed word lists (for example `PROFANITY`)"
  type = object({
    managed_word_lists_config = optional(list(object({
      type           = string
      input_action   = optional(string)
      input_enabled  = optional(bool)
      output_action  = optional(string)
      output_enabled = optional(bool)
    })), [])
    words_config = optional(list(object({
      text           = string
      input_action   = optional(string)
      input_enabled  = optional(bool)
      output_action  = optional(string)
      output_enabled = optional(bool)
    })), [])
  })
  default = null
}

variable "timeouts" {
  description = "Create, update and delete timeouts for the guardrail"
  type = object({
    create = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}

################################################################################
# Guardrail Version
################################################################################

variable "create_version" {
  description = "Determines whether a numbered guardrail version is published. A new version is published whenever the guardrail changes, except for tag-only changes. Account-level enforcement requires a numbered version"
  type        = bool
  default     = true
}

variable "version_description" {
  description = "Description of the guardrail version"
  type        = string
  default     = null
}

variable "version_skip_destroy" {
  description = "Whether to keep superseded guardrail versions instead of deleting them. Keep them if callers pin a specific version"
  type        = bool
  default     = null
}

################################################################################
# Resource Policy
################################################################################

variable "create_resource_policy" {
  description = "Determines whether a resource-based policy is attached to the guardrail, for example to share it with an AWS Organization"
  type        = bool
  default     = false
}

variable "source_resource_policy_documents" {
  description = "List of IAM policy documents that are merged together into the resource policy. Statements must have unique `sid`s"
  type        = list(string)
  default     = []
}

variable "override_resource_policy_documents" {
  description = "List of IAM policy documents that are merged together into the resource policy. In merging, statements with non-blank `sid`s will override statements with the same `sid`"
  type        = list(string)
  default     = []
}

variable "resource_policy_statements" {
  description = "A map of IAM policy [statements](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document#statement) for the resource policy. `resources` defaults to the guardrail ARN"
  type = map(object({
    sid           = optional(string)
    actions       = optional(list(string))
    not_actions   = optional(list(string))
    effect        = optional(string, "Allow")
    resources     = optional(list(string))
    not_resources = optional(list(string))
    principals = optional(list(object({
      type        = string
      identifiers = list(string)
    })))
    not_principals = optional(list(object({
      type        = string
      identifiers = list(string)
    })))
    condition = optional(list(object({
      test     = string
      variable = string
      values   = list(string)
    })))
  }))
  default = null
}

################################################################################
# Enforced Guardrail Configuration
################################################################################

variable "create_enforced_configuration" {
  description = "Determines whether this guardrail is enforced on every model invocation in the account and Region. This affects all callers in the account, not only this module's consumers"
  type        = bool
  default     = false

  validation {
    condition     = !var.create_enforced_configuration || var.create_version
    error_message = "`create_enforced_configuration` requires `create_version`, because enforcement needs a numbered guardrail version."
  }
}

variable "enforced_configuration" {
  description = "Which models the account-level enforcement applies to (`included_models = [\"ALL\"]` when omitted) and how much of each request is guarded (`SELECTIVE` or `COMPREHENSIVE`)"
  type = object({
    model_enforcement = optional(object({
      included_models = list(string)
      excluded_models = optional(list(string), [])
    }))
    selective_content_guarding = optional(object({
      messages = optional(string)
      system   = optional(string)
    }))
  })
  default  = {}
  nullable = false
}
