terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "project_name" { type = string }
variable "environment" { type = string }
variable "cluster_name" { type = string }
variable "oidc_provider_arn" { type = string }
variable "oidc_provider_url" { type = string }
variable "namespace" { type = string }
variable "service_account_name" { type = string }
variable "alert_topic_arn" { type = string }
variable "image_repository_arn" {
  description = "Recovery ECR repository to inspect; null disables the in-cluster image check."
  type        = string
  default     = null
}
variable "runbook_url" {
  type = string
  validation {
    condition     = can(regex("^https://", var.runbook_url))
    error_message = "The runbook URL must be an HTTPS URL."
  }
}

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:${var.namespace}:${var.service_account_name}"]
    }
    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "monitor" {
  name               = "${var.project_name}-${var.environment}-cluster-readiness"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

data "aws_iam_policy_document" "publish" {
  statement {
    actions   = ["cloudwatch:PutMetricData"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "cloudwatch:namespace"
      values   = var.image_repository_arn == null ? ["MultiRegionDR/ClusterReadiness"] : ["MultiRegionDR/ClusterReadiness", "MultiRegionDR/ImageReadiness"]
    }
  }
  dynamic "statement" {
    for_each = var.image_repository_arn == null ? [] : [var.image_repository_arn]
    content {
      actions   = ["ecr:DescribeImages"]
      resources = [statement.value]
    }
  }
}

resource "aws_iam_role_policy" "publish" {
  role   = aws_iam_role.monitor.id
  policy = data.aws_iam_policy_document.publish.json
}

resource "aws_cloudwatch_metric_alarm" "readiness" {
  for_each            = toset(["NodesReady", "DeploymentReady"])
  alarm_name          = "${var.project_name}-${var.environment}-kubernetes-${lower(each.key)}"
  alarm_description   = "${each.key} is unhealthy or its verifier stopped publishing. Runbook: ${var.runbook_url}"
  namespace           = "MultiRegionDR/ClusterReadiness"
  metric_name         = each.key
  dimensions          = { ClusterName = var.cluster_name }
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 5
  datapoints_to_alarm = 3
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"
  alarm_actions       = [var.alert_topic_arn]
}

output "role_arn" {
  value = aws_iam_role.monitor.arn
}
