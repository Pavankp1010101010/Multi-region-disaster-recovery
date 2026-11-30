mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  project_name         = "example"
  environment          = "recovery"
  cluster_name         = "example-recovery"
  oidc_provider_arn    = "arn:aws:iam::123456789012:oidc-provider/example.com"
  oidc_provider_url    = "https://example.com"
  namespace            = "default"
  service_account_name = "example-monitor"
  alert_topic_arn      = "arn:aws:sns:us-west-2:123456789012:example-recovery-alerts"
  runbook_url          = "https://example.com/runbook"
}

run "readiness_alarms" {
  command = plan
  assert {
    condition     = length(aws_cloudwatch_metric_alarm.readiness) == 2 && alltrue([for alarm in aws_cloudwatch_metric_alarm.readiness : alarm.namespace == "MultiRegionDR/ClusterReadiness" && alarm.dimensions["ClusterName"] == var.cluster_name && alarm.treat_missing_data == "breaching" && alarm.datapoints_to_alarm == 3 && contains(alarm.alarm_actions, var.alert_topic_arn)])
    error_message = "Both readiness alarms must alert on unhealthy or missing metrics."
  }

  assert {
    condition     = anytrue([for c in data.aws_iam_policy_document.assume.statement[0].condition : contains(c.values, "system:serviceaccount:default:example-monitor")]) && anytrue([for c in data.aws_iam_policy_document.publish.statement[0].condition : contains(c.values, "MultiRegionDR/ClusterReadiness")])
    error_message = "The IAM role must restrict its service account and metric namespace."
  }

}

run "image_policy" {
  command = plan
  variables {
    image_repository_arn = "arn:aws:ecr:us-west-2:123456789012:repository/example"
  }
  assert {
    condition     = length(data.aws_iam_policy_document.publish.statement) == 2 && contains(data.aws_iam_policy_document.publish.statement[1].actions, "ecr:DescribeImages") && contains(data.aws_iam_policy_document.publish.statement[1].resources, var.image_repository_arn)
    error_message = "Image verification must be limited to describing the configured recovery repository."
  }
}
