output "eks_cluster_role_arn" {
  description = "ARN of the IAM role the EKS control plane assumes."
  value       = aws_iam_role.eks_cluster.arn
}

output "eks_cluster_role_name" {
  description = "Name of the IAM role the EKS control plane assumes."
  value       = aws_iam_role.eks_cluster.name
}

output "eks_node_role_arn" {
  description = "ARN of the IAM role EKS worker nodes assume."
  value       = aws_iam_role.eks_node.arn
}

output "eks_node_role_name" {
  description = "Name of the IAM role EKS worker nodes assume."
  value       = aws_iam_role.eks_node.name
}
