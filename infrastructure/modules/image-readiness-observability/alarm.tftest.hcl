mock_provider "aws" {}

variables {
  project_name    = "example"
  environment     = "recovery"
  repository_name = "example-app"
  alert_topic_arn = "arn:aws:sns:us-west-2:123456789012:example-recovery-alerts"
  runbook_url     = "https://example.com/runbook"
}

run "image_alarm" {
  command = plan
  assert {
    condition     = aws_cloudwatch_metric_alarm.image_readiness.namespace == "MultiRegionDR/ImageReadiness" && aws_cloudwatch_metric_alarm.image_readiness.metric_name == "ImageAvailable" && aws_cloudwatch_metric_alarm.image_readiness.dimensions["Repository"] == var.repository_name && aws_cloudwatch_metric_alarm.image_readiness.statistic == "Minimum"
    error_message = "The alarm must monitor the verifier's repository-specific availability metric."
  }
  assert {
    condition     = aws_cloudwatch_metric_alarm.image_readiness.period == 900 && aws_cloudwatch_metric_alarm.image_readiness.evaluation_periods == 2 && aws_cloudwatch_metric_alarm.image_readiness.datapoints_to_alarm == 2 && aws_cloudwatch_metric_alarm.image_readiness.threshold == 1 && aws_cloudwatch_metric_alarm.image_readiness.treat_missing_data == "breaching"
    error_message = "The alarm must report missing verifier heartbeats and unavailable images."
  }

  assert {
    condition     = contains(aws_cloudwatch_metric_alarm.image_readiness.alarm_actions, var.alert_topic_arn) && strcontains(aws_cloudwatch_metric_alarm.image_readiness.alarm_description, var.runbook_url)
    error_message = "The alarm must include the alert topic and runbook."
  }

}

run "cluster_image_alarm" {
  command = plan
  variables {
    in_cluster_verifier = true
  }
  assert {
    condition     = aws_cloudwatch_metric_alarm.image_readiness.period == 60 && aws_cloudwatch_metric_alarm.image_readiness.evaluation_periods == 5 && aws_cloudwatch_metric_alarm.image_readiness.datapoints_to_alarm == 3 && aws_cloudwatch_metric_alarm.image_readiness.treat_missing_data == "breaching" && aws_cloudwatch_metric_alarm.image_readiness.dimensions["Verifier"] == "Kubernetes"
    error_message = "The cluster verifier alarm must monitor one-minute heartbeats and missing data."
  }
}
