variable "project_name" {
  description = "Short project identifier used in resource names and tags."
  type        = string
}

variable "enable_cluster_readiness" {
  description = "Create Kubernetes readiness alarms and an IRSA publisher role."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_cluster_readiness || var.enable_alert_notifications
    error_message = "Kubernetes readiness monitoring requires alert notifications."
  }
}

variable "enable_in_cluster_image_readiness" {
  description = "Use the recovery Kubernetes verifier for one-minute ECR image checks."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_in_cluster_image_readiness || (var.enable_cluster_readiness && var.enable_image_readiness_observability)
    error_message = "In-cluster image checks require Kubernetes and image readiness monitoring."
  }
}

variable "cluster_readiness_namespace" {
  type    = string
  default = "default"
}

variable "cluster_readiness_service_account" {
  description = "Must match the readiness verifier service account rendered by Helm."
  type        = string
  default     = "dr-demo-app-dr-demo-app-readiness"
}

variable "cluster_readiness_runbook_url" {
  type    = string
  default = "https://github.com/Pavankp1010101010/Multi-region-disaster-recovery/blob/main/docs/runbooks/cluster-readiness-alerts.md"
}

variable "aws_region" {
  description = "AWS region for this environment."
  type        = string
  default     = "us-west-2"
}

variable "environment_role" {
  description = "This environment's role. Must be \"recovery\" for this root module."
  type        = string
  default     = "recovery"

  validation {
    condition     = var.environment_role == "recovery"
    error_message = "This root module is for the recovery environment only."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for this environment's VPC. Deliberately non-overlapping with the primary environment's CIDR, in case future VPC peering/transit gateway connectivity is needed."
  type        = string
  default     = "10.1.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones to spread subnets across."
  type        = number
  default     = 2
}

variable "enable_nat_gateway" {
  description = "Whether to create NAT gateway(s) for private subnet egress."
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use a single shared NAT gateway instead of one per AZ, to reduce cost."
  type        = bool
  default     = true
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version."
  type        = string
  default     = "1.31"
}

variable "node_instance_types" {
  description = "EC2 instance types for the EKS managed node group. Defaults to a Free Tier-eligible type."
  type        = list(string)
  default     = ["t3.small"]
}

variable "node_desired_size" {
  description = "Desired number of worker nodes."
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum number of worker nodes."
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum number of worker nodes."
  type        = number
  default     = 3
}

variable "cluster_public_access_cidrs" {
  description = "CIDR blocks allowed to reach the public EKS API endpoint. Deliberately defaults to a non-functional placeholder — set to your own IP/CIDR before applying."
  type        = list(string)
  default     = ["127.0.0.1/32"]
}

variable "endpoint_public_access" {
  description = "Whether the EKS API server endpoint is reachable from the public internet. Defaults to false (private-only)."
  type        = bool
  default     = false
}

variable "primary_state_bucket" {
  description = "Name of the S3 bucket holding the primary environment's Terraform state (from bootstrap/state-backend output)."
  type        = string
}

variable "primary_state_key" {
  description = "Object key for the primary environment's state file within the shared state bucket."
  type        = string
  default     = "primary/foundation.tfstate"
}

variable "primary_state_region" {
  description = "Region of the shared state bucket itself (where bootstrap/state-backend was applied), not necessarily this environment's own AWS region."
  type        = string
  default     = "us-east-1"
}

variable "db_instance_class" {
  description = "RDS instance class for the read replica. Should generally match the primary's instance class."
  type        = string
  default     = "db.t3.micro"
}

variable "db_allocated_storage_gb" {
  description = "Allocated storage in GiB for the read replica."
  type        = number
  default     = 20
}

variable "db_name" {
  description = "Database name (informational only for a replica; inherited from the source)."
  type        = string
  default     = "dr_demo"
}

variable "db_master_username" {
  description = "Master username (informational only for a replica; inherited from the source)."
  type        = string
  default     = "dr_demo_admin"
}

variable "enable_db_backup_replication" {
  description = "Enable cross-region automated backup replication. Transfer, backup storage, and a destination KMS key incur additional charges."
  type        = bool
  default     = false
}

variable "db_replicated_backup_retention_days" {
  description = "Retention period for replicated automated backups, subject to AWS account restrictions."
  type        = number
  default     = 7

  validation {
    condition     = var.db_replicated_backup_retention_days >= 1 && var.db_replicated_backup_retention_days <= 35 && floor(var.db_replicated_backup_retention_days) == var.db_replicated_backup_retention_days
    error_message = "db_replicated_backup_retention_days must be a whole number between 1 and 35."
  }

}

variable "enable_alert_notifications" {
  description = "Create an encrypted SNS topic and email subscriptions for regional recovery alarms."
  type        = bool
  default     = false
}

variable "alert_notification_emails" {
  description = "Email addresses for regional recovery alerts; subscriptions require confirmation."
  type        = set(string)
  default     = []
}

variable "enable_replica_observability" {
  description = "Create recovery database replica-lag alarms; requires regional alert notifications."
  type        = bool
  default     = false

  validation {
    condition     = !var.enable_replica_observability || var.enable_alert_notifications
    error_message = "Replica observability requires enable_alert_notifications."
  }
}

variable "enable_s3_replication_observability" {
  description = "Create destination-region S3 replication latency monitoring; enable metrics at the source first."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_s3_replication_observability || var.enable_alert_notifications
    error_message = "S3 replication observability requires alert notifications."
  }
}

variable "s3_replication_runbook_url" {
  type    = string
  default = "https://github.com/Pavankp1010101010/Multi-region-disaster-recovery/blob/main/docs/runbooks/s3-replication-alerts.md"
}

variable "s3_replication_latency_threshold_seconds" {
  description = "S3 replication latency warning threshold, not an RPO guarantee."
  type        = number
  default     = 300
}

variable "enable_image_readiness_observability" {
  description = "Create a recovery ECR image verifier alarm; requires alert notifications and the scheduled verifier workflow."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_image_readiness_observability || var.enable_alert_notifications
    error_message = "Image readiness observability requires alert notifications."
  }
}

variable "image_readiness_runbook_url" {
  type    = string
  default = "https://github.com/Pavankp1010101010/Multi-region-disaster-recovery/blob/main/docs/runbooks/image-readiness-alerts.md"
}

variable "enable_recovery_dashboard" {
  description = "Create a combined recovery dashboard after regional monitoring and primary readiness checks are enabled."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_recovery_dashboard || (var.enable_service_observability && var.enable_replica_observability && var.enable_s3_replication_observability && var.enable_image_readiness_observability)
    error_message = "The recovery dashboard requires service, replica, S3 and image monitoring."
  }
}

variable "replica_lag_threshold_seconds" {
  description = "Replica lag warning threshold in seconds; not an RPO guarantee."
  type        = number
  default     = 300
}

variable "replica_alert_runbook_url" {
  description = "HTTPS URL for the replica alert runbook; customize for your deployment."
  type        = string
  default     = "https://github.com/Pavankp1010101010/Multi-region-disaster-recovery/blob/main/docs/runbooks/replica-alerts.md"
}

variable "enable_service_observability" {
  description = "Monitor the deployed service ALB; requires alert notifications and existing load balancer resources."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_service_observability || (var.enable_alert_notifications && var.service_load_balancer_name != "" && var.service_target_group_name != "")
    error_message = "Service observability requires alert notifications and load balancer and target group names."
  }
}

variable "service_load_balancer_name" {
  type    = string
  default = ""
}

variable "service_target_group_name" {
  type    = string
  default = ""
}

variable "service_alert_runbook_url" {
  type    = string
  default = "https://github.com/Pavankp1010101010/Multi-region-disaster-recovery/blob/main/docs/runbooks/service-alerts.md"
}

variable "service_error_threshold" {
  description = "Five-minute ALB and target 5xx count that triggers an alert."
  type        = number
  default     = 5
}

variable "service_latency_threshold_seconds" {
  description = "Target response time p95 alert threshold in seconds."
  type        = number
  default     = 2
}
