module "wrapper" {
  source = "../../modules/invocation-logging"

  for_each = var.items

  attach_s3_bucket_policy                = try(each.value.attach_s3_bucket_policy, var.defaults.attach_s3_bucket_policy, false)
  cloudwatch_config                      = try(each.value.cloudwatch_config, var.defaults.cloudwatch_config, null)
  cloudwatch_log_group_class             = try(each.value.cloudwatch_log_group_class, var.defaults.cloudwatch_log_group_class, null)
  cloudwatch_log_group_kms_key_id        = try(each.value.cloudwatch_log_group_kms_key_id, var.defaults.cloudwatch_log_group_kms_key_id, null)
  cloudwatch_log_group_name              = try(each.value.cloudwatch_log_group_name, var.defaults.cloudwatch_log_group_name, "/aws/bedrock/model-invocations")
  cloudwatch_log_group_retention_in_days = try(each.value.cloudwatch_log_group_retention_in_days, var.defaults.cloudwatch_log_group_retention_in_days, 90)
  cloudwatch_log_group_tags              = try(each.value.cloudwatch_log_group_tags, var.defaults.cloudwatch_log_group_tags, {})
  create                                 = try(each.value.create, var.defaults.create, true)
  create_cloudwatch_log_group            = try(each.value.create_cloudwatch_log_group, var.defaults.create_cloudwatch_log_group, true)
  create_iam_role                        = try(each.value.create_iam_role, var.defaults.create_iam_role, true)
  embedding_data_delivery_enabled        = try(each.value.embedding_data_delivery_enabled, var.defaults.embedding_data_delivery_enabled, null)
  iam_role_description                   = try(each.value.iam_role_description, var.defaults.iam_role_description, "Allows Amazon Bedrock to deliver model invocation logs to CloudWatch Logs")
  iam_role_name                          = try(each.value.iam_role_name, var.defaults.iam_role_name, "bedrock-invocation-logging")
  iam_role_path                          = try(each.value.iam_role_path, var.defaults.iam_role_path, null)
  iam_role_permissions_boundary          = try(each.value.iam_role_permissions_boundary, var.defaults.iam_role_permissions_boundary, null)
  iam_role_tags                          = try(each.value.iam_role_tags, var.defaults.iam_role_tags, {})
  iam_role_use_name_prefix               = try(each.value.iam_role_use_name_prefix, var.defaults.iam_role_use_name_prefix, true)
  image_data_delivery_enabled            = try(each.value.image_data_delivery_enabled, var.defaults.image_data_delivery_enabled, null)
  override_s3_bucket_policy_documents    = try(each.value.override_s3_bucket_policy_documents, var.defaults.override_s3_bucket_policy_documents, [])
  region                                 = try(each.value.region, var.defaults.region, null)
  s3_config                              = try(each.value.s3_config, var.defaults.s3_config, null)
  source_s3_bucket_policy_documents      = try(each.value.source_s3_bucket_policy_documents, var.defaults.source_s3_bucket_policy_documents, [])
  tags                                   = try(each.value.tags, var.defaults.tags, {})
  text_data_delivery_enabled             = try(each.value.text_data_delivery_enabled, var.defaults.text_data_delivery_enabled, null)
  video_data_delivery_enabled            = try(each.value.video_data_delivery_enabled, var.defaults.video_data_delivery_enabled, null)
}
