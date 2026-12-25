module "wrapper" {
  source = "../../modules/model-access"

  for_each = var.items

  create                           = try(each.value.create, var.defaults.create, true)
  create_use_case_for_model_access = try(each.value.create_use_case_for_model_access, var.defaults.create_use_case_for_model_access, false)
  model_agreements                 = try(each.value.model_agreements, var.defaults.model_agreements, {})
  region                           = try(each.value.region, var.defaults.region, null)
  use_case_for_model_access        = try(each.value.use_case_for_model_access, var.defaults.use_case_for_model_access, null)
}
