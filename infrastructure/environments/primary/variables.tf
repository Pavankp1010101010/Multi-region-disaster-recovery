variable "project_name" {
  description = "Short project identifier used in resource names and tags."
  type        = string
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
