# Mocked plan of the example. It does not replace a real-account plan.
mock_provider "aws" {}

run "default_accepts_nothing" {
  command = plan

  assert {
    condition     = length(module.model_access.model_agreements) == 0 && module.model_access.use_case_for_model_access_submitted == false
    error_message = "With the default variables, nothing should be accepted or submitted."
  }
}
