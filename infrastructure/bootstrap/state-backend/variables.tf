variable "aws_region" {
  description = "AWS region in which to create the Terraform state bucket. One state backend/bucket is sufficient to hold state for every environment (primary, recovery, global) via distinct object keys."
  type        = string
}

variable "project_name" {
  description = "Short project identifier used in resource names and tags."
  type        = string
}

variable "bucket_name_override" {
  description = "Optional explicit bucket name. If not set, a name is generated as \"<project_name>-tfstate-<random suffix>\" to guarantee global uniqueness."
  type        = string
  default     = ""
}
