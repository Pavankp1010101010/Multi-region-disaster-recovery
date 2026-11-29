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

variable "tags" {
  description = "Additional tags to apply to all resources created by this module."
  type        = map(string)
  default     = {}
}
