variable "project_name" {
  description = "Short project identifier used in resource names and tags. Keep this generic/reusable across readers' own deployments."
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

variable "vpc_cidr" {
  description = "CIDR block for the VPC. Use a distinct, non-overlapping range per region if you plan to peer or connect the two VPCs."
  type        = string
  default     = "10.0.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones to spread subnets across."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2
    error_message = "az_count must be at least 2 for a resilient EKS cluster."
  }
}

variable "enable_nat_gateway" {
  description = "Whether to create NAT gateway(s) so private subnets have outbound internet access. Disable to save cost if workloads do not need outbound internet access (e.g. all dependencies reached via VPC endpoints)."
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "When enable_nat_gateway is true, use a single shared NAT gateway instead of one per availability zone. Reduces cost at the expense of AZ-level fault isolation for outbound traffic — an explicit trade-off for a portfolio/demo-scale project."
  type        = bool
  default     = true
}

variable "enable_flow_logs" {
  description = "Whether to enable VPC Flow Logs to CloudWatch Logs for network visibility/security monitoring."
  type        = bool
  default     = true
}

variable "flow_logs_retention_days" {
  description = "CloudWatch Logs retention period for VPC Flow Logs, in days. Kept short by default to control cost."
  type        = number
  default     = 14
}

variable "tags" {
  description = "Additional tags to apply to all resources created by this module."
  type        = map(string)
  default     = {}
}
