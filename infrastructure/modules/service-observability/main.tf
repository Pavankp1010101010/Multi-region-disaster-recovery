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

variable "load_balancer_name" {
  type = string
}

variable "target_group_name" {
  type = string
}

variable "node_autoscaling_group_name" {
  description = "Auto Scaling group backing the EKS managed node group."
  type        = string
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

variable "error_threshold" {
  description = "Total ALB and target 5xx errors in five minutes that trigger an alarm."
  type        = number
  default     = 5
  validation {
    condition     = var.error_threshold >= 1
    error_message = "The error threshold must be at least one."
  }
}

variable "latency_threshold_seconds" {
  description = "Target response time p95 threshold in seconds."
  type        = number
  default     = 2
  validation {
    condition     = var.latency_threshold_seconds > 0
    error_message = "The latency threshold must be positive."
  }
}

data "aws_lb" "service" {
  name = var.load_balancer_name
}

data "aws_lb_target_group" "service" {
  name = var.target_group_name
}

data "aws_region" "current" {}

locals {
  prefix = "${var.project_name}-${var.environment}-service"
  dimensions = {
    LoadBalancer = data.aws_lb.service.arn_suffix
    TargetGroup  = data.aws_lb_target_group.service.arn_suffix
  }
}

resource "aws_cloudwatch_metric_alarm" "healthy_targets" {
  alarm_name          = "${local.prefix}-no-healthy-targets"
  alarm_description   = "No healthy service targets, or target health data is missing. Runbook: ${var.runbook_url}"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HealthyHostCount"
  dimensions          = local.dimensions
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 3
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"
  alarm_actions       = [var.alert_topic_arn]

  lifecycle {
    precondition {
      condition     = contains(data.aws_lb_target_group.service.load_balancer_arns, data.aws_lb.service.arn)
      error_message = "The selected target group must be attached to the selected load balancer."
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "server_errors" {
  alarm_name          = "${local.prefix}-server-errors"
  alarm_description   = "ALB and target 5xx responses exceed the five-minute threshold. Runbook: ${var.runbook_url}"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = var.error_threshold
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alert_topic_arn]

  metric_query {
    id          = "errors"
    expression  = "FILL(target_errors, 0) + FILL(alb_errors, 0)"
    label       = "ALB and target 5xx responses"
    return_data = true
  }

  metric_query {
    id = "target_errors"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_Target_5XX_Count"
      dimensions  = local.dimensions
      period      = 300
      stat        = "Sum"
    }
  }

  metric_query {
    id = "alb_errors"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_ELB_5XX_Count"
      dimensions  = { LoadBalancer = data.aws_lb.service.arn_suffix }
      period      = 300
      stat        = "Sum"
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "latency" {
  alarm_name          = "${local.prefix}-latency"
  alarm_description   = "Target response time p95 exceeds the configured threshold. Runbook: ${var.runbook_url}"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "TargetResponseTime"
  dimensions          = local.dimensions
  extended_statistic  = "p95"
  period              = 300
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.latency_threshold_seconds
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alert_topic_arn]
}

resource "aws_cloudwatch_metric_alarm" "node_capacity" {
  alarm_name          = "${local.prefix}-node-capacity"
  alarm_description   = "Node group in-service capacity is below desired capacity or metrics are missing. Runbook: ${var.runbook_url}"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  evaluation_periods  = 5
  datapoints_to_alarm = 5
  treat_missing_data  = "breaching"
  alarm_actions       = [var.alert_topic_arn]

  metric_query {
    id          = "shortfall"
    expression  = "IF(FILL(desired, -1) < 0, 1, IF(FILL(inservice, -1) < 0, 1, IF(desired > inservice, 1, 0)))"
    label       = "Node capacity shortfall"
    return_data = true
  }

  metric_query {
    id = "desired"
    metric {
      namespace   = "AWS/AutoScaling"
      metric_name = "GroupDesiredCapacity"
      dimensions  = { AutoScalingGroupName = var.node_autoscaling_group_name }
      period      = 60
      stat        = "Average"
    }
  }

  metric_query {
    id = "inservice"
    metric {
      namespace   = "AWS/AutoScaling"
      metric_name = "GroupInServiceInstances"
      dimensions  = { AutoScalingGroupName = var.node_autoscaling_group_name }
      period      = 60
      stat        = "Average"
    }
  }
}

resource "aws_cloudwatch_dashboard" "service" {
  dashboard_name = local.prefix
  dashboard_body = jsonencode({
    widgets = [
      {
        type       = "text", x = 0, y = 0, width = 24, height = 2
        properties = { markdown = "## ${var.environment} service\nALB health is not proof of end-to-end recovery readiness. [Runbook](${var.runbook_url})" }
      },
      {
        type = "metric", x = 0, y = 2, width = 12, height = 6
        properties = {
          title   = "Healthy targets (maximum)"
          region  = data.aws_region.current.name
          period  = 60
          stat    = "Maximum"
          metrics = [["AWS/ApplicationELB", "HealthyHostCount", "LoadBalancer", local.dimensions.LoadBalancer, "TargetGroup", local.dimensions.TargetGroup]]
        }

      },
      {
        type = "metric", x = 12, y = 2, width = 12, height = 6
        properties = {
          title  = "Requests and target responses"
          region = data.aws_region.current.name
          period = 300
          stat   = "Sum"
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", local.dimensions.LoadBalancer, "TargetGroup", local.dimensions.TargetGroup],
            [".", "HTTPCode_Target_2XX_Count", ".", ".", ".", "."],
            [".", "HTTPCode_Target_4XX_Count", ".", ".", ".", "."],
            [".", "HTTPCode_Target_5XX_Count", ".", ".", ".", "."],
            [".", "HTTPCode_ELB_5XX_Count", "LoadBalancer", local.dimensions.LoadBalancer]
          ]
        }
      },
      {
        type = "metric", x = 0, y = 8, width = 12, height = 6
        properties = {
          title   = "Target response time p95 (seconds)"
          region  = data.aws_region.current.name
          period  = 300
          stat    = "p95"
          metrics = [["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", local.dimensions.LoadBalancer, "TargetGroup", local.dimensions.TargetGroup]]
        }
      },
      {
        type = "metric", x = 12, y = 8, width = 12, height = 6
        properties = {
          title  = "Node group desired and in-service instances"
          region = data.aws_region.current.name
          period = 60
          stat   = "Average"
          metrics = [
            ["AWS/AutoScaling", "GroupDesiredCapacity", "AutoScalingGroupName", var.node_autoscaling_group_name],
            [".", "GroupInServiceInstances", ".", "."]
          ]
        }
      }
    ]
  })
}

output "load_balancer_arn_suffix" {
  value = data.aws_lb.service.arn_suffix
}

output "target_group_arn_suffix" {
  value = data.aws_lb_target_group.service.arn_suffix
}
