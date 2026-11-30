terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "project_name" {
  description = "Short project identifier used in resource names."
  type        = string
}

variable "monthly_limit_usd" {
  description = "Monthly budget limit in USD. This is a notification threshold, not a hard spending cap - AWS does not stop resource creation or billing when exceeded."
  type        = string
  default     = "100"
}

variable "notification_emails" {
  description = "Email addresses to notify when spend crosses alert thresholds. Use a personal email, not an organization/work email, for a personal portfolio project."
  type        = list(string)
}

variable "alert_thresholds_percent" {
  description = "Percentages of the budget limit at which to send an alert (actual spend, not forecasted)."
  type        = list(number)
  default     = [50, 80, 100]
}

resource "aws_budgets_budget" "monthly_cost" {
  name         = "${var.project_name}-monthly-cost"
  budget_type  = "COST"
  limit_amount = var.monthly_limit_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = var.alert_thresholds_percent
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = var.notification_emails
    }
  }
}

output "budget_name" {
  value = aws_budgets_budget.monthly_cost.name
}
