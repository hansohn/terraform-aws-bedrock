mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_bedrock_inference_profile" {
    defaults = {
      inference_profile_arn = "arn:aws:bedrock:us-east-1:123456789012:inference-profile/us.anthropic.example-v1:0"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  # A cross-Region profile lists the same model once per Region it routes to.
  mock_resource "aws_bedrock_inference_profile" {
    defaults = {
      arn = "arn:aws:bedrock:us-east-1:123456789012:application-inference-profile/abc123"
      models = [
        { model_arn = "arn:aws:bedrock:us-east-1::foundation-model/anthropic.example-v1:0" },
        { model_arn = "arn:aws:bedrock:us-west-2::foundation-model/anthropic.example-v1:0" },
      ]
    }
  }
}

variables {
  name      = "team-a"
  copy_from = "us.anthropic.example-v1:0"

  tags = {
    CostCenter = "1234"
  }
}

run "disabled" {
  command = plan

  variables {
    create    = false
    name      = null
    copy_from = null
  }

  assert {
    condition     = length(aws_bedrock_inference_profile.this) == 0 && length(data.aws_iam_policy_document.consumer) == 0
    error_message = "No resources should be planned when create is false."
  }
}

run "profile_id_is_looked_up" {
  command = plan

  assert {
    condition     = length(data.aws_bedrock_inference_profile.copy_from) == 1
    error_message = "A system-defined profile ID should be looked up."
  }

  assert {
    condition     = aws_bedrock_inference_profile.this[0].model_source[0].copy_from == "arn:aws:bedrock:us-east-1:123456789012:inference-profile/us.anthropic.example-v1:0"
    error_message = "The profile should copy from the looked-up ARN."
  }

  assert {
    condition     = aws_bedrock_inference_profile.this[0].tags == tomap({ CostCenter = "1234" })
    error_message = "Cost allocation tags should be applied to the profile."
  }
}

run "arn_is_passed_through" {
  command = plan

  variables {
    copy_from = "arn:aws:bedrock:us-east-1::foundation-model/anthropic.example-v1:0"
  }

  assert {
    condition     = length(data.aws_bedrock_inference_profile.copy_from) == 0
    error_message = "An ARN should not trigger a lookup."
  }

  assert {
    condition     = aws_bedrock_inference_profile.this[0].model_source[0].copy_from == "arn:aws:bedrock:us-east-1::foundation-model/anthropic.example-v1:0"
    error_message = "An ARN should be used unchanged."
  }
}

run "consumer_policy" {
  command = apply

  assert {
    condition     = length(data.aws_iam_policy_document.consumer[0].statement) == 2
    error_message = "Without a guardrail, the policy should have the profile and the foundation model statements."
  }

  assert {
    condition     = data.aws_iam_policy_document.consumer[0].statement[0].resources == toset(["arn:aws:bedrock:us-east-1:123456789012:application-inference-profile/abc123"])
    error_message = "The first statement should grant the inference profile."
  }

  assert {
    condition     = data.aws_iam_policy_document.consumer[0].statement[1].resources == toset(["arn:aws:bedrock:*::foundation-model/anthropic.example-v1:0"])
    error_message = "Foundation models should be granted once, in every Region."
  }

  assert {
    condition = anytrue([
      for c in data.aws_iam_policy_document.consumer[0].statement[1].condition :
      c.variable == "bedrock:InferenceProfileArn" && c.values == tolist(["arn:aws:bedrock:us-east-1:123456789012:application-inference-profile/abc123"])
    ])
    error_message = "Foundation model access should be limited to calls through this profile."
  }

  assert {
    condition     = length(aws_iam_policy.consumer) == 0
    error_message = "The IAM policy should be opt-in."
  }
}

run "consumer_policy_with_guardrail" {
  command = apply

  variables {
    consumer_policy_guardrail = {
      arn         = "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"
      version     = "3"
      profile_arn = "arn:aws:bedrock:us-east-1:123456789012:guardrail-profile/us.guardrail.v1:0"
    }
  }

  assert {
    condition     = [for st in data.aws_iam_policy_document.consumer[0].statement : st.sid] == ["InvokeInferenceProfile", "InvokeFoundationModelsThroughProfile", "DenyProfileWithoutGuardrail", "DenyModelsWithoutGuardrail", "ApplyGuardrail"]
    error_message = "A guardrail should add two deny statements and an ApplyGuardrail statement."
  }

  assert {
    condition     = data.aws_iam_policy_document.consumer[0].statement[2].effect == "Deny" && data.aws_iam_policy_document.consumer[0].statement[2].resources == toset(["arn:aws:bedrock:us-east-1:123456789012:application-inference-profile/abc123"])
    error_message = "The profile deny should only cover this profile."
  }

  assert {
    condition     = one(data.aws_iam_policy_document.consumer[0].statement[2].condition).test == "StringNotEquals" && one(data.aws_iam_policy_document.consumer[0].statement[2].condition).values == tolist(["arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1:3"])
    error_message = "The guardrail identifier should be qualified with the version."
  }

  assert {
    condition = data.aws_iam_policy_document.consumer[0].statement[3].effect == "Deny" && length([
      for c in data.aws_iam_policy_document.consumer[0].statement[3].condition : c
      if c.test == "StringEquals" && c.variable == "bedrock:InferenceProfileArn" && c.values == tolist(["arn:aws:bedrock:us-east-1:123456789012:application-inference-profile/abc123"])
    ]) == 1
    error_message = "The model deny should only apply through this profile, so other profiles for the same model are not blocked."
  }

  assert {
    condition = data.aws_iam_policy_document.consumer[0].statement[4].resources == toset([
      "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1",
      "arn:aws:bedrock:*:123456789012:guardrail-profile/us.guardrail.v1:0",
    ])
    error_message = "ApplyGuardrail should cover the unqualified guardrail ARN and the guardrail profile in every Region."
  }
}

run "consumer_policy_with_draft_guardrail" {
  command = apply

  variables {
    consumer_policy_guardrail = {
      arn     = "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"
      version = "DRAFT"
    }
  }

  assert {
    condition     = one(data.aws_iam_policy_document.consumer[0].statement[2].condition).values == tolist(["arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"])
    error_message = "For DRAFT, the guardrail identifier should be the unqualified ARN."
  }

  assert {
    condition     = data.aws_iam_policy_document.consumer[0].statement[4].resources == toset(["arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"])
    error_message = "Without a profile ARN, ApplyGuardrail should only cover the guardrail."
  }
}

run "consumer_policy_with_encrypted_guardrail" {
  command = apply

  variables {
    consumer_policy_guardrail = {
      arn         = "arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"
      kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/k1"
    }
  }

  assert {
    condition     = one(data.aws_iam_policy_document.consumer[0].statement[2].condition).values == tolist(["arn:aws:bedrock:us-east-1:123456789012:guardrail/gr1"])
    error_message = "Without a version, the guardrail identifier should be the unqualified ARN (DRAFT)."
  }

  assert {
    condition     = data.aws_iam_policy_document.consumer[0].statement[5].sid == "DecryptGuardrail" && data.aws_iam_policy_document.consumer[0].statement[5].resources == toset(["arn:aws:kms:us-east-1:123456789012:key/k1"])
    error_message = "Callers should be able to decrypt a guardrail encrypted with a customer managed key."
  }
}

run "consumer_policy_guardrail_requires_arn" {
  command = plan

  variables {
    consumer_policy_guardrail = {
      arn = null
    }
  }

  expect_failures = [var.consumer_policy_guardrail]
}

# The guardrail and its KMS key can be created in the same apply as the profile.
run "guardrail_known_after_apply" {
  command = apply

  module {
    source = "./tests/fixtures/unknown-guardrail"
  }

  assert {
    condition     = output.consumer_policy_arn != null
    error_message = "The consumer policy should accept a guardrail that is unknown at plan time."
  }
}

run "disabled_ignores_guardrail_without_arn" {
  command = plan

  variables {
    create = false
    consumer_policy_guardrail = {
      arn = null
    }
  }

  assert {
    condition     = output.arn == null && output.consumer_policy_json == null
    error_message = "A disabled module should accept the output of a disabled guardrail."
  }
}

run "create_consumer_policy" {
  command = apply

  variables {
    create_consumer_policy = true
    consumer_policy_tags = {
      Owner = "team-a"
    }
  }

  assert {
    condition     = aws_iam_policy.consumer[0].name_prefix == "team-a-"
    error_message = "The policy name should default to a prefix of the profile name."
  }

  assert {
    condition     = aws_iam_policy.consumer[0].tags == tomap({ CostCenter = "1234", Owner = "team-a" })
    error_message = "Policy tags should merge module and policy tags."
  }
}

run "copy_from_is_required" {
  command = plan

  variables {
    copy_from = null
  }

  expect_failures = [var.copy_from]
}

run "global_profile_model_arn" {
  command = apply

  # A global profile lists a foundation model ARN with no Region.
  override_resource {
    target = aws_bedrock_inference_profile.this[0]
    values = {
      arn = "arn:aws:bedrock:us-east-1:123456789012:application-inference-profile/abc123"
      models = [
        { model_arn = "arn:aws:bedrock:::foundation-model/anthropic.example-v1:0" },
      ]
    }
  }

  variables {
    create_consumer_policy = true
  }

  assert {
    condition     = data.aws_iam_policy_document.consumer[0].statement[1].resources == toset(["arn:aws:bedrock:*::foundation-model/anthropic.example-v1:0"])
    error_message = "A Region-less model ARN should be granted with a wildcard Region."
  }
}
