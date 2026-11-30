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
  default     = "us-east-1"
}

variable "environment_role" {
  description = "This environment's role. Must be \"primary\" for this root module."
  type        = string
  default     = "primary"

  validation {
    condition     = var.environment_role == "primary"
    error_message = "This root module is for the primary environment only."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for this environment's VPC."
  type        = string
  default     = "10.0.0.0/16"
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

variable "enable_budget_alert" {
  description = "Whether to create an account-wide AWS Budgets cost alert from this environment."
  type        = bool
  default     = false
}

variable "budget_monthly_limit_usd" {
  description = "Monthly budget notification threshold in USD. Not a hard spending cap."
  type        = string
  default     = "100"
}

variable "budget_notification_emails" {
  description = "Email addresses to notify on budget threshold alerts. Use a personal email for a personal portfolio project."
  type        = list(string)
  default     = []
}

variable "db_engine_version" {
  description = "PostgreSQL engine version for the primary RDS instance."
  type        = string
  default     = "16.16"
}

variable "db_instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.micro"
}

variable "db_allocated_storage_gb" {
  description = "Allocated storage in GiB for the primary RDS instance."
  type        = number
  default     = 20
}

variable "db_name" {
  description = "Initial database name created on the primary RDS instance."
  type        = string
  default     = "dr_demo"
}

variable "db_master_username" {
  description = "Master username for the primary RDS instance."
  type        = string
  default     = "dr_demo_admin"
}

variable "db_backup_retention_days" {
  description = "Automated backup retention period in days. Must be > 0 to support a cross-region read replica."
  type        = number
  default     = 7
}

variable "db_secret_replica_region" {
  description = "Optional recovery region for replicating the primary connection secret. Replication incurs additional Secrets Manager charges."
  type        = string
  default     = null

  validation {
    condition     = var.db_secret_replica_region == null ? true : trimspace(var.db_secret_replica_region) != "" && var.db_secret_replica_region != var.aws_region
    error_message = "db_secret_replica_region must be null or a non-empty region different from aws_region."
  }
}

variable "enable_ecr_replication" {
  description = "Whether to configure ECR cross-region replication from this (primary) registry to the recovery region."
  type        = bool
  default     = false
}

variable "ecr_replication_destination_region" {
  description = "AWS region ECR images should be replicated to."
  type        = string
  default     = "us-west-2"
}

variable "enable_github_actions_identity" {
  description = "Create an OIDC role for the GitHub Actions image publisher."
  type        = bool
  default     = false
}

variable "github_repository" {
  description = "GitHub owner/repository authorized to assume the image publisher role."
  type        = string
  default     = ""

  validation {
    condition     = !var.enable_github_actions_identity || can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository must be an owner/repository pair when the publisher identity is enabled."
  }
}

variable "github_branch" {
  description = "Literal GitHub branch authorized to publish images."
  type        = string
  default     = "main"
}

variable "github_owner_id" {
  description = "Immutable GitHub owner ID if the repository uses immutable OIDC subjects; otherwise null."
  type        = string
  default     = null
}

variable "github_repository_id" {
  description = "Immutable GitHub repository ID if the repository uses immutable OIDC subjects; otherwise null."
  type        = string
  default     = null
}

variable "manage_github_oidc_provider" {
  description = "Create the account-wide GitHub OIDC provider; leave false if already managed elsewhere."
  type        = bool
  default     = false
}

variable "enable_image_readiness_metrics" {
  description = "Allow the GitHub identity to publish recovery image readiness metrics."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_image_readiness_metrics || var.enable_github_actions_identity
    error_message = "Image readiness metrics require the GitHub Actions identity."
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

variable "enable_s3_replication" {
  description = "Whether to configure S3 cross-region replication to the recovery region. Requires the recovery environment's bucket to already exist, so this is typically false on a first-time apply and flipped to true afterward (apply primary -> recovery -> primary again)."
  type        = bool
  default     = false
}

variable "enable_s3_replication_metrics" {
  description = "Publish S3 replication metrics; requires replication and incurs custom metric charges."
  type        = bool
  default     = false

  validation {
    condition     = !var.enable_s3_replication_metrics || var.enable_s3_replication
    error_message = "S3 replication metrics require S3 replication."
  }
}

variable "enable_s3_replication_observability" {
  description = "Create source-region S3 replication failure monitoring."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_s3_replication_observability || (var.enable_s3_replication_metrics && var.enable_alert_notifications)
    error_message = "S3 replication observability requires replication metrics and alert notifications."
  }
}

variable "s3_replication_runbook_url" {
  type    = string
  default = "https://github.com/Pavankp1010101010/Multi-region-disaster-recovery/blob/main/docs/runbooks/s3-replication-alerts.md"
}

variable "enable_readiness_observability" {
  description = "Create external readiness checks and alarms in us-east-1."
  type        = bool
  default     = false
  validation {
    condition     = !var.enable_readiness_observability || (var.aws_region == "us-east-1" && var.enable_alert_notifications && length(var.readiness_endpoints) > 0)
    error_message = "Readiness monitoring requires a us-east-1 primary, alert notifications and at least one endpoint."
  }
}

variable "readiness_endpoints" {
  description = "Named endpoint hostnames for external HTTP /readyz checks."
  type        = map(string)
  default     = {}
}

variable "readiness_runbook_url" {
  type    = string
  default = "https://github.com/Pavankp1010101010/Multi-region-disaster-recovery/blob/main/docs/runbooks/readiness-alerts.md"
}

variable "recovery_state_bucket" {
  description = "Name of the S3 bucket holding the recovery environment's Terraform state. Required when enable_s3_replication is true."
  type        = string
  default     = ""
}

variable "recovery_state_key" {
  description = "Object key for the recovery environment's state file within the shared state bucket."
  type        = string
  default     = "recovery/foundation.tfstate"
}

variable "recovery_state_region" {
  description = "Region of the shared state bucket itself (where bootstrap/state-backend was applied)."
  type        = string
  default     = "us-east-1"
}
