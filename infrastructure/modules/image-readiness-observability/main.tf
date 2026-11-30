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

variable "repository_name" {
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

variable "in_cluster_verifier" {
  description = "Use one-minute heartbeats from the recovery cluster rather than the scheduled GitHub verifier."
  type        = bool
  default     = false
}

resource "aws_cloudwatch_metric_alarm" "image_readiness" {
  alarm_name          = "${var.project_name}-${var.environment}-image-readiness"
  alarm_description   = "The promoted image is unavailable in recovery ECR or the verifier stopped publishing. Runbook: ${var.runbook_url}"
  namespace           = "MultiRegionDR/ImageReadiness"
  metric_name         = "ImageAvailable"
  dimensions          = merge({ Repository = var.repository_name }, var.in_cluster_verifier ? { Verifier = "Kubernetes" } : {})
  statistic           = "Minimum"
  period              = var.in_cluster_verifier ? 60 : 900
  evaluation_periods  = var.in_cluster_verifier ? 5 : 2
  datapoints_to_alarm = var.in_cluster_verifier ? 3 : 2
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"
  alarm_actions       = [var.alert_topic_arn]
}
