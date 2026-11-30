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
  type = string
}

variable "environment" {
  type = string
}

variable "endpoints" {
  description = "Named application endpoint hostnames to check at /readyz."
  type        = map(string)
  validation {
    condition     = length(var.endpoints) > 0 && alltrue([for name, host in var.endpoints : can(regex("^[a-z0-9-]+$", name)) && can(regex("^[a-zA-Z0-9][a-zA-Z0-9.-]*[a-zA-Z0-9]$", host))])
    error_message = "Provide named endpoint hostnames without schemes, ports or paths."
  }
}

variable "alert_topic_arn" {
  type = string
}

variable "runbook_url" {
  type = string
  validation {
    condition     = can(regex("^https://", var.runbook_url))
    error_message = "The runbook URL must be an HTTPS URL."
  }
}

data "aws_region" "current" {}

resource "aws_route53_health_check" "readiness" {
  for_each          = var.endpoints
  fqdn              = each.value
  port              = 80
  type              = "HTTP"
  resource_path     = "/readyz"
  failure_threshold = 3
  request_interval  = 30

  tags = {
    Name = "${var.project_name}-${var.environment}-readiness-${each.key}"
  }
}

resource "aws_cloudwatch_metric_alarm" "readiness" {
  for_each            = var.endpoints
  alarm_name          = "${var.project_name}-${var.environment}-readiness-${each.key}"
  alarm_description   = "External readiness check is unhealthy or its metrics are missing. Runbook: ${var.runbook_url}"
  namespace           = "AWS/Route53"
  metric_name         = "HealthCheckStatus"
  dimensions          = { HealthCheckId = aws_route53_health_check.readiness[each.key].id }
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 3
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"
  alarm_actions       = [var.alert_topic_arn]

  lifecycle {
    precondition {
      condition     = data.aws_region.current.name == "us-east-1"
      error_message = "Route 53 health check metrics and their alarm must use us-east-1."
    }
  }
}

resource "aws_cloudwatch_dashboard" "readiness" {
  dashboard_name = "${var.project_name}-${var.environment}-readiness"
  dashboard_body = jsonencode({
    widgets = [
      {
        type = "text", x = 0, y = 0, width = 24, height = 2
        properties = {
          markdown = "## External readiness\nThese checks reach /readyz but do not validate replication, all pods or full recovery. [Runbook](${var.runbook_url})"
        }

      },
      {
        type = "metric", x = 0, y = 2, width = 24, height = 6
        properties = {
          title  = "Regional readiness (1 = healthy, 0 = unhealthy)"
          region = "us-east-1"
          period = 60
          stat   = "Minimum"
          metrics = [for name in sort(keys(var.endpoints)) :
            ["AWS/Route53", "HealthCheckStatus", "HealthCheckId", aws_route53_health_check.readiness[name].id, { label = name }]
          ]
        }
      }
    ]
  })
}

output "health_check_ids" {
  description = "Route 53 health check IDs keyed by endpoint name."
  value       = { for name, check in aws_route53_health_check.readiness : name => check.id }
}
