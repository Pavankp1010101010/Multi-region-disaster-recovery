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

# Reads the primary environment's outputs (specifically its RDS instance
# ARN) from its remote state, so the recovery read replica can be created
# without manually copying values between environments. Region here is the
# state bucket's own region (set at bootstrap time), not this environment's
# AWS region.
data "terraform_remote_state" "primary" {
  backend = "s3"
  config = {
    bucket = var.primary_state_bucket
    key    = var.primary_state_key
    region = var.primary_state_region
  }
}

module "rds" {
  source = "../../modules/rds-postgres"

  project_name         = var.project_name
  environment          = var.environment_role
  vpc_id               = module.networking.vpc_id
  private_subnet_ids   = module.networking.private_subnet_ids
  vpc_cidr_block       = module.networking.vpc_cidr_block
  instance_class       = var.db_instance_class
  allocated_storage_gb = var.db_allocated_storage_gb
  database_name        = var.db_name
  master_username      = var.db_master_username
  is_replica           = true
  replicate_source_db  = data.terraform_remote_state.primary.outputs.db_instance_arn
}

resource "aws_kms_key" "replicated_backups" {
  count                   = var.enable_db_backup_replication ? 1 : 0
  description             = "Encrypts replicated automated database backups in the recovery region."
  enable_key_rotation     = true
  deletion_window_in_days = 30
}

resource "aws_db_instance_automated_backups_replication" "this" {
  count                  = var.enable_db_backup_replication ? 1 : 0
  source_db_instance_arn = data.terraform_remote_state.primary.outputs.db_instance_arn
  retention_period       = var.db_replicated_backup_retention_days
  kms_key_id             = aws_kms_key.replicated_backups[0].arn
}

module "s3_storage" {
  source = "../../modules/s3-storage"

  project_name             = var.project_name
  environment              = var.environment_role
  is_replication_source    = false
  create_app_access_role   = true
  oidc_provider_arn        = module.eks_cluster.oidc_provider_arn
  oidc_provider_url        = module.eks_cluster.oidc_provider_url
  app_namespace            = "default"
  app_service_account_name = "dr-demo-app-dr-demo-app"
}

module "alert_notifications" {
  count  = var.enable_alert_notifications ? 1 : 0
  source = "../../modules/alert-notifications"

  project_name        = var.project_name
  environment         = var.environment_role
  notification_emails = var.alert_notification_emails
}

module "replica_observability" {
  count  = var.enable_replica_observability ? 1 : 0
  source = "../../modules/replica-observability"

  project_name           = var.project_name
  environment            = var.environment_role
  db_instance_identifier = module.rds.db_instance_identifier
  alert_topic_arn        = module.alert_notifications[0].topic_arn
  runbook_url            = var.replica_alert_runbook_url
  lag_threshold_seconds  = var.replica_lag_threshold_seconds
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
  image_repository_arn = var.enable_in_cluster_image_readiness ? module.ecr_repository.repository_arn : null
}

module "s3_replication_observability" {
  count  = var.enable_s3_replication_observability ? 1 : 0
  source = "../../modules/s3-replication-observability"

  project_name              = var.project_name
  environment               = var.environment_role
  source_bucket             = data.terraform_remote_state.primary.outputs.s3_bucket_name
  destination_bucket        = module.s3_storage.bucket_name
  source_region             = false
  alert_topic_arn           = module.alert_notifications[0].topic_arn
  runbook_url               = var.s3_replication_runbook_url
  latency_threshold_seconds = var.s3_replication_latency_threshold_seconds
}

module "image_readiness_observability" {
  count  = var.enable_image_readiness_observability ? 1 : 0
  source = "../../modules/image-readiness-observability"

  project_name        = var.project_name
  environment         = var.environment_role
  repository_name     = module.ecr_repository.repository_name
  alert_topic_arn     = module.alert_notifications[0].topic_arn
  runbook_url         = var.image_readiness_runbook_url
  in_cluster_verifier = var.enable_in_cluster_image_readiness
}

module "recovery_dashboard" {
  count  = var.enable_recovery_dashboard ? 1 : 0
  source = "../../modules/recovery-dashboard"

  project_name               = var.project_name
  environment                = var.environment_role
  load_balancer              = module.service_observability[0].load_balancer_arn_suffix
  target_group               = module.service_observability[0].target_group_arn_suffix
  autoscaling_group          = module.eks_cluster.node_group_autoscaling_group_name
  database                   = module.rds.db_instance_identifier
  source_bucket              = data.terraform_remote_state.primary.outputs.s3_bucket_name
  destination_bucket         = module.s3_storage.bucket_name
  repository_name            = module.ecr_repository.repository_name
  cluster_name               = module.eks_cluster.cluster_name
  image_check_period         = var.enable_in_cluster_image_readiness ? 60 : 900
  image_verifier             = var.enable_in_cluster_image_readiness ? "Kubernetes" : ""
  readiness_health_check_ids = try(data.terraform_remote_state.primary.outputs.readiness_health_check_ids, {})
}
