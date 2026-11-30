output "vpc_id" {
  value = module.networking.vpc_id
}

output "vpc_cidr_block" {
  value = module.networking.vpc_cidr_block
}

output "public_subnet_ids" {
  value = module.networking.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.networking.private_subnet_ids
}

output "availability_zones" {
  value = module.networking.availability_zones
}

output "nat_gateway_ids" {
  value = module.networking.nat_gateway_ids
}

output "eks_cluster_role_arn" {
  value = module.iam_cluster_roles.eks_cluster_role_arn
}

output "eks_node_role_arn" {
  value = module.iam_cluster_roles.eks_node_role_arn
}

output "aws_region" {
  value = var.aws_region
}

output "eks_cluster_name" {
  value = module.eks_cluster.cluster_name
}

output "eks_cluster_endpoint" {
  value = module.eks_cluster.cluster_endpoint
}

output "eks_oidc_provider_arn" {
  value = module.eks_cluster.oidc_provider_arn
}

output "eks_lb_controller_role_arn" {
  value = module.eks_cluster.lb_controller_role_arn
}

output "ecr_repository_url" {
  value = module.ecr_repository.repository_url
}

output "github_actions_publisher_role_arn" {
  value = var.enable_github_actions_identity ? module.github_actions_identity[0].role_arn : null
}

output "alert_topic_arn" {
  value = var.enable_alert_notifications ? module.alert_notifications[0].topic_arn : null
}

output "cluster_readiness_role_arn" {
  value = var.enable_cluster_readiness ? module.cluster_readiness[0].role_arn : null
}

output "readiness_health_check_ids" {
  value = var.enable_readiness_observability ? module.readiness_observability[0].health_check_ids : {}
}

output "db_instance_arn" {
  value = module.rds.db_instance_arn
}

output "db_instance_endpoint" {
  value = module.rds.db_instance_endpoint
}

output "db_secret_arn" {
  value = module.rds.secret_arn
}

output "s3_bucket_name" {
  value = module.s3_storage.bucket_name
}

output "s3_bucket_arn" {
  value = module.s3_storage.bucket_arn
}

output "s3_kms_key_arn" {
  value = module.s3_storage.kms_key_arn
}

output "s3_app_access_role_arn" {
  value = module.s3_storage.app_access_role_arn
}
