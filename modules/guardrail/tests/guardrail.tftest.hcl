mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }

  mock_resource "aws_bedrock_guardrail" {
    defaults = {
      guardrail_arn = "arn:aws:bedrock:us-east-1:123456789012:guardrail/abc123"
      guardrail_id  = "abc123"
      version       = "DRAFT"
    }
  }

  mock_resource "aws_bedrock_guardrail_version" {
    defaults = {
      version = "1"
    }
  }
}

variables {
  name                      = "test"
  blocked_input_messaging   = "Blocked input."
  blocked_outputs_messaging = "Blocked output."

  content_policy_config = {
    filters_config = [
      { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
    ]
  }

  tags = {
    Environment = "test"
  }
}

run "disabled" {
  command = plan

  variables {
    create = false
    name   = null
  }

  assert {
    condition     = length(aws_bedrock_guardrail.this) == 0 && length(aws_bedrock_guardrail_version.this) == 0
    error_message = "No resources should be planned when create is false."
  }

  assert {
    condition     = output.guardrail_arn == null && output.guardrail_identifier == null
    error_message = "Outputs should be null when create is false."
  }

  # An object, not null: a null object would drop the guardrail requirement.
  assert {
    condition     = output.consumer_policy_guardrail != null && alltrue([for v in values(output.consumer_policy_guardrail) : v == null])
    error_message = "consumer_policy_guardrail should be an object of null attributes when create is false."
  }
}

run "defaults" {
  command = apply

  assert {
    condition     = length(aws_bedrock_guardrail_version.this) == 1
    error_message = "A guardrail version should be published by default."
  }

  assert {
    condition     = length(aws_bedrock_guardrail_resource_policy.this) == 0 && length(aws_bedrock_enforced_guardrail_configuration.this) == 0
    error_message = "Resource policy and account-level enforcement must be opt-in."
  }

  assert {
    condition     = output.guardrail_identifier == "arn:aws:bedrock:us-east-1:123456789012:guardrail/abc123:1"
    error_message = "guardrail_identifier should be the guardrail ARN qualified with the published version."
  }

  assert {
    condition     = aws_bedrock_guardrail.this[0].tags == tomap({ Environment = "test" })
    error_message = "Tags should be applied to the guardrail."
  }

  assert {
    condition     = length(aws_bedrock_guardrail.this[0].cross_region_config) == 0
    error_message = "cross_region_config should be omitted when not set."
  }
}

run "draft_only" {
  command = apply

  variables {
    create_version = false
  }

  assert {
    condition     = output.version == "DRAFT" && output.guardrail_identifier == "arn:aws:bedrock:us-east-1:123456789012:guardrail/abc123"
    error_message = "Without a published version, the identifier should be the unqualified ARN."
  }

  assert {
    condition     = output.consumer_policy_guardrail.version == "DRAFT" && output.consumer_policy_guardrail.profile_arn == null && output.consumer_policy_guardrail.kms_key_arn == null
    error_message = "consumer_policy_guardrail should name the DRAFT version and omit the unset attributes."
  }
}

run "consumer_policy_guardrail" {
  command = apply

  variables {
    kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/k1"
    cross_region_config = {
      guardrail_profile_identifier = "us.guardrail.v1:0"
    }
  }

  assert {
    condition = output.consumer_policy_guardrail == {
      arn         = "arn:aws:bedrock:us-east-1:123456789012:guardrail/abc123"
      version     = "1"
      profile_arn = "arn:aws:bedrock:us-east-1:123456789012:guardrail-profile/us.guardrail.v1:0"
      kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/k1"
    }
    error_message = "consumer_policy_guardrail should carry the ARN, version, profile and KMS key."
  }
}

run "guardrail_profile_id_is_expanded" {
  command = plan

  variables {
    cross_region_config = {
      guardrail_profile_identifier = "us.guardrail.v1:0"
    }
    content_policy_config = {
      filters_config = [
        { type = "HATE", input_strength = "HIGH", output_strength = "HIGH" },
      ]
      tier_config = { tier_name = "STANDARD" }
    }
  }

  assert {
    condition     = aws_bedrock_guardrail.this[0].cross_region_config[0].guardrail_profile_identifier == "arn:aws:bedrock:us-east-1:123456789012:guardrail-profile/us.guardrail.v1:0"
    error_message = "A guardrail profile ID should be expanded to an ARN in the guardrail's Region."
  }
}

run "guardrail_profile_arn_is_passed_through" {
  command = plan

  variables {
    cross_region_config = {
      guardrail_profile_identifier = "arn:aws:bedrock:us-west-2:123456789012:guardrail-profile/us.guardrail.v1:0"
    }
  }

  assert {
    condition     = aws_bedrock_guardrail.this[0].cross_region_config[0].guardrail_profile_identifier == "arn:aws:bedrock:us-west-2:123456789012:guardrail-profile/us.guardrail.v1:0"
    error_message = "A guardrail profile ARN should be used unchanged."
  }
}

run "standard_tier_requires_cross_region" {
  command = plan

  variables {
    topic_policy_config = {
      topics_config = [
        { name = "investment-advice", definition = "Recommendations about specific financial investments." },
      ]
      tier_config = { tier_name = "STANDARD" }
    }
  }

  expect_failures = [var.cross_region_config]
}

run "enforcement_requires_version" {
  command = plan

  variables {
    create_version                = false
    create_enforced_configuration = true
  }

  expect_failures = [var.create_enforced_configuration]
}

run "name_is_required" {
  command = plan

  variables {
    name = null
  }

  expect_failures = [var.name]
}

run "enforced_configuration" {
  command = apply

  variables {
    create_enforced_configuration = true
    enforced_configuration = {
      model_enforcement = {
        included_models = ["ALL"]
      }
    }
  }

  assert {
    condition     = aws_bedrock_enforced_guardrail_configuration.this[0].guardrail_version == "1"
    error_message = "Enforcement should use the published version."
  }

  assert {
    condition     = length(aws_bedrock_enforced_guardrail_configuration.this[0].model_enforcement[0].excluded_models) == 0
    error_message = "excluded_models should default to an empty list."
  }
}

run "resource_policy_defaults_to_guardrail_arn" {
  command = apply

  # The mocked provider cannot render policy JSON, so assert on the statements the
  # module builds and give the mocked document a valid body.
  override_data {
    target = data.aws_iam_policy_document.resource_policy
    values = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  variables {
    create_resource_policy = true
    resource_policy_statements = {
      org = {
        actions = ["bedrock:ApplyGuardrail", "bedrock:GetGuardrail"]
        principals = [
          { type = "AWS", identifiers = ["*"] },
        ]
        condition = [
          { test = "StringEquals", variable = "aws:PrincipalOrgID", values = ["o-example"] },
        ]
      }
    }
  }

  assert {
    condition     = data.aws_iam_policy_document.resource_policy[0].statement[0].resources == toset(["arn:aws:bedrock:us-east-1:123456789012:guardrail/abc123"])
    error_message = "Resource policy statements should default to the guardrail ARN."
  }

  assert {
    condition     = data.aws_iam_policy_document.resource_policy[0].statement[0].sid == "org"
    error_message = "Statement sid should default to the map key."
  }

  assert {
    condition     = aws_bedrock_guardrail_resource_policy.this[0].resource_arn == "arn:aws:bedrock:us-east-1:123456789012:guardrail/abc123"
    error_message = "The resource policy should attach to the guardrail."
  }
}

run "resource_policy_requires_statements" {
  command = plan

  override_data {
    target = data.aws_iam_policy_document.resource_policy
    values = {
      json = "{\"Version\":\"2012-10-17\"}"
    }
  }

  variables {
    create_resource_policy = true
  }

  expect_failures = [aws_bedrock_guardrail_resource_policy.this]
}

run "enforced_configuration_null_uses_default" {
  command = apply

  variables {
    create_enforced_configuration = true
    enforced_configuration        = null
  }

  assert {
    condition     = length(aws_bedrock_enforced_guardrail_configuration.this) == 1
    error_message = "A null enforced_configuration should fall back to its default and still enforce."
  }

  assert {
    condition     = length(aws_bedrock_enforced_guardrail_configuration.this[0].model_enforcement) == 0
    error_message = "The default should leave model_enforcement to the provider, which enforces on every model."
  }
}
