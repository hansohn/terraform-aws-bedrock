module "wrapper" {
  source = "../../modules/guardrail"

  for_each = var.items

  blocked_input_messaging             = try(each.value.blocked_input_messaging, var.defaults.blocked_input_messaging, null)
  blocked_outputs_messaging           = try(each.value.blocked_outputs_messaging, var.defaults.blocked_outputs_messaging, null)
  content_policy_config               = try(each.value.content_policy_config, var.defaults.content_policy_config, null)
  contextual_grounding_policy_config  = try(each.value.contextual_grounding_policy_config, var.defaults.contextual_grounding_policy_config, null)
  create                              = try(each.value.create, var.defaults.create, true)
  create_enforced_configuration       = try(each.value.create_enforced_configuration, var.defaults.create_enforced_configuration, false)
  create_resource_policy              = try(each.value.create_resource_policy, var.defaults.create_resource_policy, false)
  create_version                      = try(each.value.create_version, var.defaults.create_version, true)
  cross_region_config                 = try(each.value.cross_region_config, var.defaults.cross_region_config, null)
  description                         = try(each.value.description, var.defaults.description, null)
  enforced_configuration              = try(each.value.enforced_configuration, var.defaults.enforced_configuration, {})
  kms_key_arn                         = try(each.value.kms_key_arn, var.defaults.kms_key_arn, null)
  name                                = try(each.value.name, var.defaults.name, null)
  override_resource_policy_documents  = try(each.value.override_resource_policy_documents, var.defaults.override_resource_policy_documents, [])
  region                              = try(each.value.region, var.defaults.region, null)
  resource_policy_statements          = try(each.value.resource_policy_statements, var.defaults.resource_policy_statements, null)
  sensitive_information_policy_config = try(each.value.sensitive_information_policy_config, var.defaults.sensitive_information_policy_config, null)
  source_resource_policy_documents    = try(each.value.source_resource_policy_documents, var.defaults.source_resource_policy_documents, [])
  tags                                = try(each.value.tags, var.defaults.tags, {})
  timeouts                            = try(each.value.timeouts, var.defaults.timeouts, null)
  topic_policy_config                 = try(each.value.topic_policy_config, var.defaults.topic_policy_config, null)
  version_description                 = try(each.value.version_description, var.defaults.version_description, null)
  version_skip_destroy                = try(each.value.version_skip_destroy, var.defaults.version_skip_destroy, null)
  word_policy_config                  = try(each.value.word_policy_config, var.defaults.word_policy_config, null)
}
