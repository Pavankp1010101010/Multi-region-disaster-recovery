mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      name = "us-east-1"
    }
  }
}

variables {
  project_name       = "example"
  environment        = "primary"
  source_bucket      = "example-source"
  destination_bucket = "example-destination"
  source_region      = true
  alert_topic_arn    = "arn:aws:sns:us-east-1:123456789012:example-primary-alerts"
  runbook_url        = "https://example.com/runbook"
}

run "source_failures" {
  command = plan

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.failures) == 1 && length(aws_cloudwatch_metric_alarm.latency) == 0 && aws_cloudwatch_metric_alarm.failures[0].metric_name == "OperationsFailedReplication" && aws_cloudwatch_metric_alarm.failures[0].statistic == "Sum" && aws_cloudwatch_metric_alarm.failures[0].threshold == 1 && aws_cloudwatch_metric_alarm.failures[0].treat_missing_data == "missing"
    error_message = "The source alarm must detect failed operations and not treat missing data as success."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.failures[0].dimensions["SourceBucket"] == var.source_bucket && aws_cloudwatch_metric_alarm.failures[0].dimensions["DestinationBucket"] == var.destination_bucket && aws_cloudwatch_metric_alarm.failures[0].dimensions["RuleId"] == var.rule_id && contains(aws_cloudwatch_metric_alarm.failures[0].alarm_actions, var.alert_topic_arn) && strcontains(aws_cloudwatch_metric_alarm.failures[0].alarm_description, var.runbook_url)
    error_message = "The source alarm must use the correct dimensions, topic and runbook."
  }
}

run "destination_latency" {
  command = plan
  variables {
    source_region             = false
    environment               = "recovery"
    latency_threshold_seconds = 120
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.failures) == 0 && length(aws_cloudwatch_metric_alarm.latency) == 1 && aws_cloudwatch_metric_alarm.latency[0].metric_name == "ReplicationLatency" && aws_cloudwatch_metric_alarm.latency[0].threshold == 120 && aws_cloudwatch_metric_alarm.latency[0].treat_missing_data == "missing"
    error_message = "The destination alarm must monitor latency with the configured threshold and explicit missing state."
  }

  assert {
    condition     = length(jsondecode(aws_cloudwatch_dashboard.replication.dashboard_body).widgets) == 4 && aws_cloudwatch_metric_alarm.latency[0].dimensions["SourceBucket"] == var.source_bucket && contains(aws_cloudwatch_metric_alarm.latency[0].alarm_actions, var.alert_topic_arn)
    error_message = "The destination dashboard and alert must reference the correct replication rule."
  }
}

run "invalid_threshold" {
  command = plan
  variables {
    latency_threshold_seconds = 0
  }
  expect_failures = [var.latency_threshold_seconds]
}
