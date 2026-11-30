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

variable "vpc_id" {
  description = "VPC ID to create the database and its security group in."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for the DB subnet group."
  type        = list(string)
}

variable "vpc_cidr_block" {
  description = "VPC CIDR block allowed to reach the database on the Postgres port. Keeps the database reachable only from within its own VPC (e.g. EKS worker nodes), never the public internet."
  type        = string
}

variable "engine_version" {
  description = "PostgreSQL engine version."
  type        = string
  default     = "16.16"
}

variable "instance_class" {
  description = "RDS instance class. Defaults to the smallest burstable class suitable for a portfolio/demo workload."
  type        = string
  default     = "db.t3.micro"
}

variable "allocated_storage_gb" {
  description = "Allocated storage in GiB."
  type        = number
  default     = 20
}

variable "database_name" {
  description = "Name of the initial database created on the primary instance. Ignored when creating a read replica (it inherits the source's databases)."
  type        = string
  default     = "dr_demo"
}

variable "master_username" {
  description = "Master username. Ignored when creating a read replica (it inherits the source's master user)."
  type        = string
  default     = "dr_demo_admin"
}

variable "backup_retention_days" {
  description = "Automated backup retention period in days. Must be > 0 for this instance to be usable as a cross-region replication source."
  type        = number
  default     = 7
}

variable "secret_replica_region" {
  description = "Optional AWS region in which to replicate the primary connection secret. Uses the destination region's AWS managed Secrets Manager key."
  type        = string
  default     = null

  validation {
    condition     = var.secret_replica_region == null ? true : trimspace(var.secret_replica_region) != ""
    error_message = "secret_replica_region must be null or a non-empty AWS region."
  }
}

variable "multi_az" {
  description = "Whether to deploy a Multi-AZ standby. Disabled by default to control cost for a portfolio/demo project — see docs/decisions/LIMITATIONS.md."
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Whether to enable RDS deletion protection. Disabled by default so this project's teardown instructions work without an extra manual step; enable for anything beyond a demo/portfolio exercise."
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Whether to skip taking a final snapshot on destroy. Disabled by default (a final snapshot is taken) so accidental destroys are recoverable; set true only for fast, disposable teardown of a test environment."
  type        = bool
  default     = false
}

# --- Read replica mode ---
variable "is_replica" {
  description = "When true, creates a cross-region read replica of replicate_source_db instead of a standalone primary instance."
  type        = bool
  default     = false
}

variable "replicate_source_db" {
  description = "ARN of the source DB instance to replicate from. Required when is_replica is true. Must be a full ARN (not just an identifier) for cross-region replicas."
  type        = string
  default     = null
}

variable "tags" {
  description = "Additional tags to apply to resources created by this module."
  type        = map(string)
  default     = {}
}
