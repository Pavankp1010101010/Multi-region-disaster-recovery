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

variable "db_instance_identifier" {
  type = string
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

variable "lag_threshold_seconds" {
  type    = number
  default = 300

  validation {
    condition     = var.lag_threshold_seconds > 0
    error_message = "The replica lag threshold must be positive."
  }
}

locals {
  alarm_prefix = "${var.project_name}-${var.environment}-replica"
  dimensions = {
    DBInstanceIdentifier = var.db_instance_identifier
  }
}

resource "aws_cloudwatch_metric_alarm" "replica_lag" {
  alarm_name          = "${local.alarm_prefix}-lag"
  alarm_description   = "Replica lag exceeds the configured threshold or metrics are missing. Runbook: ${var.runbook_url}"
  namespace           = "AWS/RDS"
  metric_name         = "ReplicaLag"
  dimensions          = local.dimensions
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 3
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.lag_threshold_seconds
  treat_missing_data  = "breaching"
  alarm_actions       = [var.alert_topic_arn]
}

resource "aws_cloudwatch_metric_alarm" "replica_lag_unavailable" {
  alarm_name          = "${local.alarm_prefix}-lag-unavailable"
  alarm_description   = "RDS reports replica lag as unavailable (negative). Runbook: ${var.runbook_url}"
  namespace           = "AWS/RDS"
  metric_name         = "ReplicaLag"
  dimensions          = local.dimensions
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  comparison_operator = "LessThanThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alert_topic_arn]
}
