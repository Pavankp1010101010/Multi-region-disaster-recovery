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

variable "load_balancer" {
  type = string
}

variable "target_group" {
  type = string
}

variable "autoscaling_group" {
  type = string
}

variable "database" {
  type = string
}

variable "source_bucket" {
  type = string
}

variable "destination_bucket" {
  type = string
}

variable "repository_name" {
  type = string
}

variable "cluster_name" {
  type    = string
  default = ""
}

variable "image_check_period" {
  type    = number
  default = 900
}

variable "image_verifier" {
  type    = string
  default = ""
}

variable "readiness_health_check_ids" {
  type = map(string)
  validation {
    condition     = length(var.readiness_health_check_ids) > 0
    error_message = "At least one Route 53 readiness health check is required."
  }
}

data "aws_region" "current" {}

locals {
  s3_dimensions = ["SourceBucket", var.source_bucket, "DestinationBucket", var.destination_bucket, "RuleId", "replicate-all-objects"]
}

resource "aws_cloudwatch_dashboard" "recovery" {
  dashboard_name = "${var.project_name}-${var.environment}-overview"
  dashboard_body = jsonencode({
    widgets = [
      {
        type = "text", x = 0, y = 0, width = 24, height = 3
        properties = {
          markdown = "## Recovery overview\nMissing or stale metrics are not proof of readiness. Image checks depend on the recovery verifier; external readiness checks are centralized in us-east-1. Confirm write recovery and data integrity independently."
        }
      },
      {
        type = "metric", x = 0, y = 3, width = 12, height = 6
        properties = {
          title  = "External readiness (1 = healthy)"
          region = "us-east-1"
          stat   = "Minimum"
          period = 60
          metrics = [for name in sort(keys(var.readiness_health_check_ids)) :
            ["AWS/Route53", "HealthCheckStatus", "HealthCheckId", var.readiness_health_check_ids[name], { label = name }]
          ]
        }
      },
      {
        type = "metric", x = 12, y = 3, width = 12, height = 6
        properties = {
          title   = "Recovery ALB healthy targets"
          region  = data.aws_region.current.name
          stat    = "Maximum"
          period  = 60
          metrics = [["AWS/ApplicationELB", "HealthyHostCount", "LoadBalancer", var.load_balancer, "TargetGroup", var.target_group]]
        }
      },
      {
        type = "metric", x = 0, y = 9, width = 12, height = 6
        properties = {
          title  = "Recovery node capacity"
          region = data.aws_region.current.name
          stat   = "Average"
          period = 60
          metrics = [
            ["AWS/AutoScaling", "GroupDesiredCapacity", "AutoScalingGroupName", var.autoscaling_group],
            [".", "GroupInServiceInstances", ".", "."]
          ]
        }
      },
      {
        type = "metric", x = 12, y = 9, width = 12, height = 6
        properties = {
          title   = "Database replica lag (seconds)"
          region  = data.aws_region.current.name
          stat    = "Maximum"
          period  = 60
          metrics = [["AWS/RDS", "ReplicaLag", "DBInstanceIdentifier", var.database]]
        }
      },
      {
        type = "metric", x = 0, y = 15, width = 12, height = 6
        properties = {
          title   = "S3 replication latency (seconds)"
          region  = data.aws_region.current.name
          stat    = "Maximum"
          period  = 60
          metrics = [concat(["AWS/S3", "ReplicationLatency"], local.s3_dimensions)]
        }
      },
      {
        type = "metric", x = 12, y = 15, width = 12, height = 6
        properties = {
          title   = "S3 operations pending"
          region  = data.aws_region.current.name
          stat    = "Maximum"
          period  = 60
          metrics = [concat(["AWS/S3", "OperationsPendingReplication"], local.s3_dimensions)]
        }
      },
      {
        type = "metric", x = 0, y = 21, width = 12, height = 6
        properties = {
          title   = "Promoted image in recovery ECR (1 = available)"
          region  = data.aws_region.current.name
          stat    = "Minimum"
          period  = var.image_check_period
          metrics = [concat(["MultiRegionDR/ImageReadiness", "ImageAvailable", "Repository", var.repository_name], var.image_verifier == "" ? [] : ["Verifier", var.image_verifier])]
        }
      },
      {
        type = "metric", x = 12, y = 21, width = 12, height = 6
        properties = {
          title  = "Recovery requests and responses"
          region = data.aws_region.current.name
          stat   = "Sum"
          period = 300
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.load_balancer, "TargetGroup", var.target_group],
            [".", "HTTPCode_Target_2XX_Count", ".", ".", ".", "."],
            [".", "HTTPCode_Target_5XX_Count", ".", ".", ".", "."]
          ]
        }
      },
      {
        type = "metric", x = 0, y = 27, width = 12, height = 6
        properties = {
          title  = "Kubernetes readiness (1 = ready)"
          region = data.aws_region.current.name
          stat   = "Minimum"
          period = 60
          metrics = [
            ["MultiRegionDR/ClusterReadiness", "NodesReady", "ClusterName", var.cluster_name],
            [".", "DeploymentReady", ".", "."]
          ]
        }
      },
    ]
  })
}
