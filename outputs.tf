################################################################################
# Outputs
################################################################################

output "partition" {
  description = "AWS partition the module is running in."
  value       = local.partition
}

output "tags" {
  description = "Tags applied to resources created by this module."
  value       = local.tags
}
