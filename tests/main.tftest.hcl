mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
}

variables {
  name = "module-template"
  tags = { Env = "test" }
}

run "defaults" {
  command = plan

  assert {
    condition     = output.partition == "aws"
    error_message = "Expected the aws partition."
  }

  assert {
    condition     = output.tags == { Env = "test", Name = "module-template" }
    error_message = "Expected the Name tag to be merged into the provided tags."
  }
}

run "rejects_invalid_name" {
  command = plan

  variables {
    name = "Not Valid"
  }

  expect_failures = [var.name]
}
