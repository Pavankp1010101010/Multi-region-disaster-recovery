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
