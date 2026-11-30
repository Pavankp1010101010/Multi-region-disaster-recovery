variable "project_name" { type = string }
variable "aws_region" { type = string }

variable "failback_name" {
  description = "Unique identifier for the restored failback database and its final snapshot."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,40}[a-z0-9]$", var.failback_name)) && !strcontains(var.failback_name, "--")
    error_message = "Use 2-42 lowercase letters, digits or single hyphens, beginning with a letter and ending with a letter or digit."
  }
}

variable "snapshot_identifier" {
  description = "An available encrypted manual snapshot of the fenced recovery database, copied to this region."
  type        = string
  validation {
    condition     = length(trimspace(var.snapshot_identifier)) > 0
    error_message = "An existing snapshot is required."
  }
}

variable "recovery_snapshot_arn" {
  description = "ARN of the frozen recovery database snapshot from which the target-region snapshot was copied."
  type        = string
  validation {
    condition     = can(regex("^arn:[^:]+:rds:[^:]+:[0-9]{12}:snapshot:.+$", var.recovery_snapshot_arn))
    error_message = "Provide the ARN of the source recovery snapshot."
  }
}

variable "vpc_id" { type = string }
variable "db_subnet_group_name" { type = string }
variable "client_security_group_id" {
  description = "Client group allowed to reach the new database only when access is explicitly enabled."
  type        = string
}

variable "instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "backup_retention_days" {
  description = "Automated backup retention; use at least seven days where the account permits."
  type        = number
  default     = 7
  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35 && floor(var.backup_retention_days) == var.backup_retention_days
    error_message = "Backup retention must be a whole number between 1 and 35 days."
  }
}

variable "allow_client_access" {
  description = "Explicitly allow the specified client group to access the restored database."
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Keep enabled until data and final-snapshot cleanup are explicitly reviewed."
  type        = bool
  default     = true
}
