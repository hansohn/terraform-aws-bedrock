################################################################################
# Outputs
################################################################################

output "partition" {
  description = "AWS partition the module is running in."
  value       = module.root.partition
}

output "tags" {
  description = "Tags applied to resources created by the module."
  value       = module.root.tags
}
