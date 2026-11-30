provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment_role
      ManagedBy   = "terraform"
    }
  }
}

module "networking" {
  source = "../../modules/networking"

  project_name       = var.project_name
  environment        = var.environment_role
  vpc_cidr           = var.vpc_cidr
  az_count           = var.az_count
  enable_nat_gateway = var.enable_nat_gateway
  single_nat_gateway = var.single_nat_gateway
}

module "iam_cluster_roles" {
  source = "../../modules/iam-cluster-roles"

  project_name = var.project_name
  environment  = var.environment_role
}

module "eks_cluster" {
  source = "../../modules/eks-cluster"

  project_name                = var.project_name
  environment                 = var.environment_role
  vpc_id                      = module.networking.vpc_id
  private_subnet_ids          = module.networking.private_subnet_ids
  public_subnet_ids           = module.networking.public_subnet_ids
  cluster_role_arn            = module.iam_cluster_roles.eks_cluster_role_arn
  node_role_arn               = module.iam_cluster_roles.eks_node_role_arn
  kubernetes_version          = var.kubernetes_version
  node_instance_types         = var.node_instance_types
  node_desired_size           = var.node_desired_size
  node_min_size               = var.node_min_size
  node_max_size               = var.node_max_size
  cluster_public_access_cidrs = var.cluster_public_access_cidrs
  endpoint_public_access      = var.endpoint_public_access
}

module "ecr_repository" {
  source = "../../modules/ecr-repository"

  project_name = var.project_name
  environment  = var.environment_role
}

module "rds" {
  source = "../../modules/rds-postgres"

  project_name          = var.project_name
  environment           = var.environment_role
  vpc_id                = module.networking.vpc_id
  private_subnet_ids    = module.networking.private_subnet_ids
  vpc_cidr_block        = module.networking.vpc_cidr_block
  engine_version        = var.db_engine_version
  instance_class        = var.db_instance_class
  allocated_storage_gb  = var.db_allocated_storage_gb
  database_name         = var.db_name
  master_username       = var.db_master_username
  backup_retention_days = var.db_backup_retention_days
  secret_replica_region = var.db_secret_replica_region
  is_replica            = false
}

# ECR cross-region replication: images pushed to this (primary) registry are
# automatically copied to the recovery region's registry. Replication
# configuration is a registry-level (account + region) setting, so it is
# only declared once, here, rather than duplicated per environment.
resource "aws_ecr_replication_configuration" "this" {
  count = var.enable_ecr_replication ? 1 : 0

  replication_configuration {
    rule {
      destination {
        region      = var.ecr_replication_destination_region
        registry_id = data.aws_caller_identity.current.account_id
      }
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

module "github_actions_identity" {
  count  = var.enable_github_actions_identity ? 1 : 0
  source = "../../modules/github-actions-identity"

  project_name                   = var.project_name
  github_repository              = var.github_repository
  github_branch                  = var.github_branch
  github_owner_id                = var.github_owner_id
  github_repository_id           = var.github_repository_id
  manage_oidc_provider           = var.manage_github_oidc_provider
  primary_repository_arn         = module.ecr_repository.repository_arn
  recovery_repository_arn        = "arn:${data.aws_partition.current.partition}:ecr:${var.ecr_replication_destination_region}:${data.aws_caller_identity.current.account_id}:repository/${module.ecr_repository.repository_name}"
  enable_image_readiness_metrics = var.enable_image_readiness_metrics
}

# Reads the recovery environment's state to configure S3 cross-region
# replication, once the recovery bucket already exists. Only read when
# enable_s3_replication is true, to avoid a hard apply-order dependency on
# a first-time deployment (apply primary -> recovery -> primary again with
# this enabled).
data "terraform_remote_state" "recovery" {
  count   = var.enable_s3_replication ? 1 : 0
  backend = "s3"
  config = {
    bucket = var.recovery_state_bucket
    key    = var.recovery_state_key
    region = var.recovery_state_region
  }
}

module "s3_storage" {
  source = "../../modules/s3-storage"

  project_name                        = var.project_name
  environment                         = var.environment_role
  is_replication_source               = var.enable_s3_replication
  enable_replication_metrics          = var.enable_s3_replication_metrics
  replication_destination_bucket_arn  = var.enable_s3_replication ? data.terraform_remote_state.recovery[0].outputs.s3_bucket_arn : null
  replication_destination_kms_key_arn = var.enable_s3_replication ? data.terraform_remote_state.recovery[0].outputs.s3_kms_key_arn : null
  create_app_access_role              = true
  oidc_provider_arn                   = module.eks_cluster.oidc_provider_arn
  oidc_provider_url                   = module.eks_cluster.oidc_provider_url
  app_namespace                       = "default"
  app_service_account_name            = "dr-demo-app-dr-demo-app"
}

# Account-wide budget alert. AWS Budgets is a global service reachable via
# the us-east-1 endpoint regardless of which region incurs the cost, so this
# is applied once here (primary) rather than duplicated per environment.
module "budget_alert" {
  count  = var.enable_budget_alert ? 1 : 0
  source = "../../modules/budget-alert"

  project_name        = var.project_name
  monthly_limit_usd   = var.budget_monthly_limit_usd
  notification_emails = var.budget_notification_emails
}

module "alert_notifications" {
  count  = var.enable_alert_notifications ? 1 : 0
  source = "../../modules/alert-notifications"

  project_name        = var.project_name
  environment         = var.environment_role
  notification_emails = var.alert_notification_emails
}

module "service_observability" {
  count  = var.enable_service_observability ? 1 : 0
  source = "../../modules/service-observability"

  project_name                = var.project_name
  environment                 = var.environment_role
  load_balancer_name          = var.service_load_balancer_name
  target_group_name           = var.service_target_group_name
  node_autoscaling_group_name = module.eks_cluster.node_group_autoscaling_group_name
  alert_topic_arn             = module.alert_notifications[0].topic_arn
  runbook_url                 = var.service_alert_runbook_url
  error_threshold             = var.service_error_threshold
  latency_threshold_seconds   = var.service_latency_threshold_seconds
}

module "cluster_readiness" {
  count  = var.enable_cluster_readiness ? 1 : 0
  source = "../../modules/cluster-readiness"

  project_name         = var.project_name
  environment          = var.environment_role
  cluster_name         = module.eks_cluster.cluster_name
  oidc_provider_arn    = module.eks_cluster.oidc_provider_arn
  oidc_provider_url    = module.eks_cluster.oidc_provider_url
  namespace            = var.cluster_readiness_namespace
  service_account_name = var.cluster_readiness_service_account
  alert_topic_arn      = module.alert_notifications[0].topic_arn
  runbook_url          = var.cluster_readiness_runbook_url
}

module "s3_replication_observability" {
  count  = var.enable_s3_replication_observability ? 1 : 0
  source = "../../modules/s3-replication-observability"

  project_name       = var.project_name
  environment        = var.environment_role
  source_bucket      = module.s3_storage.bucket_name
  destination_bucket = data.terraform_remote_state.recovery[0].outputs.s3_bucket_name
  source_region      = true
  alert_topic_arn    = module.alert_notifications[0].topic_arn
  runbook_url        = var.s3_replication_runbook_url
}

module "readiness_observability" {
  count  = var.enable_readiness_observability ? 1 : 0
  source = "../../modules/readiness-observability"

  project_name    = var.project_name
  environment     = var.environment_role
  endpoints       = var.readiness_endpoints
  alert_topic_arn = module.alert_notifications[0].topic_arn
  runbook_url     = var.readiness_runbook_url
}
