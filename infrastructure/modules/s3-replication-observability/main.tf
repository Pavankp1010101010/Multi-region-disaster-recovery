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

variable "source_bucket" {
  type = string
}

variable "destination_bucket" {
  type = string
}

variable "rule_id" {
  type    = string
  default = "replicate-all-objects"
}

variable "source_region" {
  description = "True in the replication source region; false in the destination region."
  type        = bool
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

variable "latency_threshold_seconds" {
  type    = number
  default = 300
  validation {
    condition     = var.latency_threshold_seconds > 0
    error_message = "The S3 replication latency threshold must be positive."
  }
}

data "aws_region" "current" {}

locals {
  prefix = "${var.project_name}-${var.environment}-s3-replication"
  dimensions = {
    SourceBucket      = var.source_bucket
    DestinationBucket = var.destination_bucket
    RuleId            = var.rule_id
  }
  metric_dimensions = ["SourceBucket", var.source_bucket, "DestinationBucket", var.destination_bucket, "RuleId", var.rule_id]
}

resource "aws_cloudwatch_metric_alarm" "failures" {
  count               = var.source_region ? 1 : 0
  alarm_name          = "${local.prefix}-failures"
  alarm_description   = "S3 reports replication failures; missing metrics are not a success signal. Runbook: ${var.runbook_url}"
  namespace           = "AWS/S3"
  metric_name         = "OperationsFailedReplication"
  dimensions          = local.dimensions
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "missing"
  alarm_actions       = [var.alert_topic_arn]
}

resource "aws_cloudwatch_metric_alarm" "latency" {
  count               = var.source_region ? 0 : 1
  alarm_name          = "${local.prefix}-latency"
  alarm_description   = "S3 replication latency exceeds the threshold; missing metrics are not a success signal. Runbook: ${var.runbook_url}"
  namespace           = "AWS/S3"
  metric_name         = "ReplicationLatency"
  dimensions          = local.dimensions
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 3
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.latency_threshold_seconds
  treat_missing_data  = "missing"
  alarm_actions       = [var.alert_topic_arn]
}

resource "aws_cloudwatch_dashboard" "replication" {
  dashboard_name = local.prefix
  dashboard_body = jsonencode({
    widgets = concat(
      [{
        type = "text", x = 0, y = 0, width = 24, height = 2
        properties = {
          markdown = "## S3 replication\nMetrics are best-effort; missing data is not proof of health. [Runbook](${var.runbook_url})"
        }
      }],
      var.source_region ? [{
        type = "metric", x = 0, y = 2, width = 12, height = 6
        properties = {
          title   = "Failed replication operations"
          region  = data.aws_region.current.name
          period  = 60
          stat    = "Sum"
          metrics = [concat(["AWS/S3", "OperationsFailedReplication"], local.metric_dimensions)]
        }
        }] : [
        for i, metric in ["ReplicationLatency", "OperationsPendingReplication", "BytesPendingReplication"] : {
          type = "metric", x = (i % 2) * 12, y = 2 + floor(i / 2) * 6, width = 12, height = 6
          properties = {
            title   = metric
            region  = data.aws_region.current.name
            period  = 60
            stat    = "Maximum"
            metrics = [concat(["AWS/S3", metric], local.metric_dimensions)]
          }
        }
      ]
    )
  })
}
