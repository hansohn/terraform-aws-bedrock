################################################################################
# Knowledge Base
################################################################################

output "knowledge_base_id" {
  description = "ID of the knowledge base"
  value       = module.knowledge_base.knowledge_base_id
}

output "data_source_id" {
  description = "ID of the documents data source. Use it to start an ingestion job"
  value       = module.knowledge_base.data_source_ids["documents"]
}

output "documents_bucket_name" {
  description = "Name of the S3 bucket to upload documents to"
  value       = module.documents_bucket.s3_bucket_id
}
