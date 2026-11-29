variable "project_name" {
  description = "Short project identifier used in resource names and tags."
  type        = string
}

variable "environment" {
  description = "Logical environment/region role, e.g. \"primary\" or \"recovery\"."
  type        = string

  validation {
    condition     = contains(["primary", "recovery"], var.environment)
    error_message = "environment must be either \"primary\" or \"recovery\"."
  }
}

variable "vpc_id" {
  description = "VPC ID to create the cluster and node group in (from the networking module)."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for worker nodes."
  type        = list(string)
}

variable "public_subnet_ids" {
  description = "Public subnet IDs, included in the cluster's VPC config so a future public ALB can be provisioned."
  type        = list(string)
}

variable "cluster_role_arn" {
  description = "IAM role ARN the EKS control plane assumes (from the iam-cluster-roles module)."
  type        = string
}

variable "node_role_arn" {
  description = "IAM role ARN EKS worker nodes assume (from the iam-cluster-roles module)."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version."
  type        = string
  default     = "1.31"
}

variable "endpoint_private_access" {
  description = "Whether the EKS API server endpoint is reachable from within the VPC."
  type        = bool
  default     = true
}

variable "endpoint_public_access" {
  description = "Whether the EKS API server endpoint is reachable from the public internet (still requires IAM authentication). Defaults to false (private-only) for a secure-by-default posture; enable explicitly (with cluster_public_access_cidrs restricted to your own IP) if you need direct kubectl access without a VPN/bastion/Session Manager."
  type        = bool
  default     = false
}

variable "cluster_public_access_cidrs" {
  description = "CIDR blocks allowed to reach the public EKS API endpoint. Deliberately defaults to a non-functional placeholder (localhost) rather than 0.0.0.0/0 — set this to your own IP/CIDR (e.g. \"<your-public-ip>/32\") before applying, or disable public access entirely and use a VPN/bastion/Session Manager instead."
  type        = list(string)
  default     = ["127.0.0.1/32"]
}

variable "node_instance_types" {
  description = "EC2 instance types for the default managed node group. Defaults to a Free Tier-eligible type so this works out-of-the-box on new/restricted AWS accounts; increase if your account allows larger instances and your workload needs more headroom."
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

variable "log_retention_days" {
  description = "CloudWatch Logs retention for EKS control plane logs."
  type        = number
  default     = 14
}

variable "tags" {
  description = "Additional tags to apply to resources created by this module."
  type        = map(string)
  default     = {}
}
