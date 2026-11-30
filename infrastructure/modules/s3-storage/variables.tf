terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

variable "project_name" {
  description = "Short project identifier used in resource names and tags."
  type        = string
}

variable "environment" {
  description = "Logical environment/region role, e.g. \"primary\" or \"recovery\"."
  type        = string
}

variable "is_replication_source" {
  description = "Whether this bucket is the source of cross-region replication (true for primary) or only a destination (false for recovery)."
  type        = bool
  default     = false
}

variable "enable_replication_metrics" {
  description = "Publish S3 replication metrics using a V2 rule with delete-marker replication enabled; incurs custom metric charges."
  type        = bool
  default     = false
}

variable "replication_destination_bucket_arn" {
  description = "ARN of the destination bucket to replicate into. Required when is_replication_source is true."
  type        = string
  default     = null
}

variable "replication_destination_kms_key_arn" {
  description = "ARN of the destination bucket's KMS key, required for replicating KMS-encrypted objects cross-region."
  type        = string
  default     = null
}

variable "noncurrent_version_expiration_days" {
  description = "Days after which noncurrent (overwritten/deleted) object versions are expired, to control storage cost on a versioned bucket."
  type        = number
  default     = 30
}

# --- Optional IRSA role for an application pod to access this bucket ---
variable "create_app_access_role" {
  description = "Whether to create an IRSA role granting a Kubernetes service account read/write access to this bucket."
  type        = bool
  default     = false
}

variable "oidc_provider_arn" {
  description = "EKS cluster's IAM OIDC provider ARN (from the eks-cluster module). Required when create_app_access_role is true."
  type        = string
  default     = null
}

variable "oidc_provider_url" {
  description = "EKS cluster's OIDC issuer URL (from the eks-cluster module). Required when create_app_access_role is true."
  type        = string
  default     = null
}

variable "app_namespace" {
  description = "Kubernetes namespace of the application service account to grant access to."
  type        = string
  default     = "default"
}

variable "app_service_account_name" {
  description = "Kubernetes service account name to grant access to."
  type        = string
  default     = "dr-demo-app"
}

variable "tags" {
  description = "Additional tags to apply to resources created by this module."
  type        = map(string)
  default     = {}
}
