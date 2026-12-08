provider "aws" {
  region = var.region
}

locals {
  name = "sandbox"

  tags = {
    Example    = local.name
    GithubRepo = "terraform-aws-bedrock"
  }
}

################################################################################
# Guardrail
################################################################################

module "guardrail" {
  source = "../../modules/guardrail"

  name                      = local.name
  description               = "Baseline content filters for experimentation"
  blocked_input_messaging   = "Sorry, I can't help with that request."
  blocked_outputs_messaging = "Sorry, I can't provide that response."

  content_policy_config = {
    filters_config = [
      { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "INSULTS", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "SEXUAL", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "VIOLENCE", input_strength = "HIGH", output_strength = "HIGH" },
      { type = "MISCONDUCT", input_strength = "HIGH", output_strength = "HIGH" },
      # Prompt attack filtering only applies to input.
      { type = "PROMPT_ATTACK", input_strength = "HIGH", output_strength = "NONE" },
    ]
  }

  # Iterate on the DRAFT without publishing a version on every change.
  create_version = false

  tags = local.tags
}

################################################################################
# Invocation Logging
################################################################################

module "invocation_logging" {
  source = "../../modules/invocation-logging"

  cloudwatch_config = {}

  cloudwatch_log_group_name              = "/aws/bedrock/${local.name}/model-invocations"
  cloudwatch_log_group_retention_in_days = 7

  tags = local.tags
}

################################################################################
# Inference Profile
################################################################################

module "inference_profile" {
  source = "../../modules/inference-profile"

  name        = local.name
  description = "Sandbox access to ${var.inference_profile_id}"
  copy_from   = var.inference_profile_id

  tags = local.tags
}
