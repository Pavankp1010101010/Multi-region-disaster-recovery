variable "project_name" {
  type = string
}

variable "rehearsal_name" {
  description = "Unique, short identifier for the isolated exercise and final snapshots."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,40}[a-z0-9]$", var.rehearsal_name)) && !strcontains(var.rehearsal_name, "--")
    error_message = "Use 2-42 lowercase letters, digits or single hyphens, beginning with a letter and ending with a letter or digit."
  }
}

variable "primary_region" { type = string }
variable "recovery_region" {
  type = string
  validation {
    condition     = var.recovery_region != var.primary_region
    error_message = "The rehearsal requires distinct primary and recovery regions."
  }
}
variable "source_snapshot_identifier" {
  description = "Identifier of an available encrypted manual primary-region snapshot to restore for the isolated source."
  type        = string
  validation {
    condition     = length(trimspace(var.source_snapshot_identifier)) > 0
    error_message = "An existing snapshot is required."
  }
}
variable "primary_db_subnet_group_name" { type = string }
variable "recovery_db_subnet_group_name" { type = string }
variable "primary_vpc_id" { type = string }
variable "recovery_vpc_id" { type = string }
variable "primary_client_security_group_id" {
  description = "Security group allowed to reach the isolated source on PostgreSQL port 5432."
  type        = string
}
variable "recovery_client_security_group_id" {
  description = "Security group allowed to reach the isolated recovery database on PostgreSQL port 5432."
  type        = string
}
variable "recovery_kms_key_arn" { type = string }

variable "instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "backup_retention_days" {
  description = "Automated backup retention for the source and promoted recovery database. Use at least seven days where the account permits."
  type        = number
  default     = 7
  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35 && floor(var.backup_retention_days) == var.backup_retention_days
    error_message = "Backup retention must be a whole number between 1 and 35 days."
  }
}

variable "fence_source_access" {
  description = "Remove rehearsal client ingress from the isolated source after stopping and draining all writers."
  type        = bool
  default     = false
}

variable "promote_recovery" {
  description = "Promote the isolated recovery replica; inspect the plan and freeze exercise writes first. Irreversible."
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Keep enabled until exercise data and final-snapshot cleanup have been explicitly reviewed."
  type        = bool
  default     = true
}
