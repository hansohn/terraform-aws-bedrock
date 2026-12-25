# The version number is not mocked here, so the mocked provider generates a new one
# each time the version resource is replaced.
mock_provider "aws" {
  mock_resource "aws_bedrock_guardrail" {
    defaults = {
      guardrail_arn = "arn:aws:bedrock:us-east-1:123456789012:guardrail/abc123"
    }
  }
}

variables {
  name                      = "test"
  blocked_input_messaging   = "Blocked input."
  blocked_outputs_messaging = "Blocked output."

  tags = {
    Environment = "test"
  }
}

run "initial" {
  command = apply
}

run "tag_change_keeps_version" {
  command = apply

  variables {
    tags = {
      Environment = "other"
    }
  }

  assert {
    condition     = output.version == run.initial.version
    error_message = "A tag-only change should not publish a new version."
  }
}

run "content_change_publishes_version" {
  command = apply

  variables {
    blocked_input_messaging = "Changed."
  }

  assert {
    condition     = output.version != run.initial.version
    error_message = "A content change should publish a new version."
  }
}
