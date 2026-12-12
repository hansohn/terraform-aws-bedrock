provider "aws" {
  region = var.region
}

################################################################################
# Model Access
################################################################################

# Nothing is accepted or submitted unless you set the variables. Each accepts legal terms
# on behalf of the account: read the module README first.
module "model_access" {
  source = "../../modules/model-access"

  model_agreements = var.model_agreements

  create_use_case_for_model_access = var.use_case_for_model_access != null
  use_case_for_model_access        = var.use_case_for_model_access
}

module "model_access_disabled" {
  source = "../../modules/model-access"

  create = false
}
