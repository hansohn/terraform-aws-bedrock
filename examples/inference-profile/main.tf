provider "aws" {
  region = var.region
}

locals {
  name = "bedrock-inference-profile"

  tags = {
    Example    = local.name
    GithubRepo = "terraform-aws-bedrock"
  }
}

################################################################################
# Inference Profile
################################################################################

# Copies a system-defined (cross-Region) inference profile and creates a consumer policy.
module "inference_profile" {
  source = "../../modules/inference-profile"

  name        = local.name
  description = "Cross-Region profile for ${var.inference_profile_id}"
  copy_from   = var.inference_profile_id

  create_consumer_policy = true
  consumer_policy_actions = [
    "bedrock:InvokeModel",
    "bedrock:InvokeModelWithResponseStream",
    "bedrock:CountTokens",
  ]

  tags = merge(local.tags, {
    CostCenter = "research"
  })
}

# A consumer policy that requires a published guardrail version.
module "inference_profile_guarded" {
  source = "../../modules/inference-profile"

  name      = "${local.name}-guarded"
  copy_from = var.inference_profile_id

  create_consumer_policy = true
  consumer_policy_guardrail = {
    arn     = module.guardrail.guardrail_arn
    version = module.guardrail.version
  }

  tags = local.tags
}

# A single-Region profile, created when you give a foundation model ARN.
module "inference_profile_single_region" {
  source = "../../modules/inference-profile"

  create = var.foundation_model_arn != null

  name      = "${local.name}-single-region"
  copy_from = var.foundation_model_arn

  tags = local.tags
}

module "inference_profile_disabled" {
  source = "../../modules/inference-profile"

  create = false
}

################################################################################
# Supporting Resources
################################################################################

module "guardrail" {
  source = "../../modules/guardrail"

  name                      = local.name
  blocked_input_messaging   = "Sorry, I can't help with that request."
  blocked_outputs_messaging = "Sorry, I can't provide that response."

  content_policy_config = {
    filters_config = [
      { type = "PROMPT_ATTACK", input_strength = "HIGH", output_strength = "NONE" },
    ]
  }

  tags = local.tags
}
