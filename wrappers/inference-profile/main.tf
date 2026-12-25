module "wrapper" {
  source = "../../modules/inference-profile"

  for_each = var.items

  consumer_policy_actions            = try(each.value.consumer_policy_actions, var.defaults.consumer_policy_actions, ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"])
  consumer_policy_description        = try(each.value.consumer_policy_description, var.defaults.consumer_policy_description, null)
  consumer_policy_guardrail          = try(each.value.consumer_policy_guardrail, var.defaults.consumer_policy_guardrail, null)
  consumer_policy_name               = try(each.value.consumer_policy_name, var.defaults.consumer_policy_name, null)
  consumer_policy_path               = try(each.value.consumer_policy_path, var.defaults.consumer_policy_path, null)
  consumer_policy_tags               = try(each.value.consumer_policy_tags, var.defaults.consumer_policy_tags, {})
  consumer_policy_use_name_prefix    = try(each.value.consumer_policy_use_name_prefix, var.defaults.consumer_policy_use_name_prefix, true)
  copy_from                          = try(each.value.copy_from, var.defaults.copy_from, null)
  create                             = try(each.value.create, var.defaults.create, true)
  create_consumer_policy             = try(each.value.create_consumer_policy, var.defaults.create_consumer_policy, false)
  description                        = try(each.value.description, var.defaults.description, null)
  name                               = try(each.value.name, var.defaults.name, null)
  override_consumer_policy_documents = try(each.value.override_consumer_policy_documents, var.defaults.override_consumer_policy_documents, [])
  region                             = try(each.value.region, var.defaults.region, null)
  source_consumer_policy_documents   = try(each.value.source_consumer_policy_documents, var.defaults.source_consumer_policy_documents, [])
  tags                               = try(each.value.tags, var.defaults.tags, {})
  timeouts                           = try(each.value.timeouts, var.defaults.timeouts, null)
}
