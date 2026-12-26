module "wrapper" {
  source = "../../modules/knowledge-base"

  for_each = var.items

  create                           = try(each.value.create, var.defaults.create, true)
  create_iam_role                  = try(each.value.create_iam_role, var.defaults.create_iam_role, true)
  data_sources                     = try(each.value.data_sources, var.defaults.data_sources, {})
  description                      = try(each.value.description, var.defaults.description, null)
  embedding_model_arn              = try(each.value.embedding_model_arn, var.defaults.embedding_model_arn, null)
  embedding_model_configuration    = try(each.value.embedding_model_configuration, var.defaults.embedding_model_configuration, null)
  iam_role_arn                     = try(each.value.iam_role_arn, var.defaults.iam_role_arn, null)
  iam_role_description             = try(each.value.iam_role_description, var.defaults.iam_role_description, "Allows an Amazon Bedrock knowledge base to read its data sources and use its vector store")
  iam_role_model_arns              = try(each.value.iam_role_model_arns, var.defaults.iam_role_model_arns, [])
  iam_role_name                    = try(each.value.iam_role_name, var.defaults.iam_role_name, "bedrock-knowledge-base")
  iam_role_path                    = try(each.value.iam_role_path, var.defaults.iam_role_path, null)
  iam_role_permissions_boundary    = try(each.value.iam_role_permissions_boundary, var.defaults.iam_role_permissions_boundary, null)
  iam_role_source_kms_key_arns     = try(each.value.iam_role_source_kms_key_arns, var.defaults.iam_role_source_kms_key_arns, [])
  iam_role_tags                    = try(each.value.iam_role_tags, var.defaults.iam_role_tags, {})
  iam_role_use_name_prefix         = try(each.value.iam_role_use_name_prefix, var.defaults.iam_role_use_name_prefix, true)
  kms_key_arn                      = try(each.value.kms_key_arn, var.defaults.kms_key_arn, null)
  name                             = try(each.value.name, var.defaults.name, "")
  region                           = try(each.value.region, var.defaults.region, null)
  source_iam_role_policy_documents = try(each.value.source_iam_role_policy_documents, var.defaults.source_iam_role_policy_documents, [])
  storage_configuration            = try(each.value.storage_configuration, var.defaults.storage_configuration, null)
  tags                             = try(each.value.tags, var.defaults.tags, {})
  type                             = try(each.value.type, var.defaults.type, "MANAGED")
}
