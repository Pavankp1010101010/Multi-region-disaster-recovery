output "vpc_id" {
  description = "ID of the created VPC."
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the created VPC."
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "IDs of the public subnets (one per AZ)."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets (one per AZ), intended for EKS worker nodes and the database."
  value       = aws_subnet.private[*].id
}

output "availability_zones" {
  description = "Availability zones used by this network."
  value       = local.az_names
}

output "nat_gateway_ids" {
  description = "IDs of the NAT gateway(s), if any were created."
  value       = aws_nat_gateway.this[*].id
}

output "flow_log_group_name" {
  description = "Name of the CloudWatch Logs group receiving VPC Flow Logs, if enabled."
  value       = var.enable_flow_logs ? aws_cloudwatch_log_group.vpc_flow_logs[0].name : null
}
