variable "region" {
  description = "Region to deploy into. Defaults to the Region set in the provider configuration"
  type        = string
  default     = null
}

variable "embedding_model_id" {
  description = "ID of the embedding model. It must support `embedding_dimensions`"
  type        = string
  default     = "amazon.titan-embed-text-v2:0"
}

variable "embedding_dimensions" {
  description = "Number of dimensions of the vectors and the index"
  type        = number
  default     = 1024
}
