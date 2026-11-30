mock_provider "aws" {}

variables {
  project_name           = "example"
  environment            = "recovery"
  db_instance_identifier = "example-replica"
  alert_topic_arn        = "arn:aws:sns:us-west-2:123456789012:example-recovery-alerts"
  runbook_url            = "https://example.com/replica-runbook"
  lag_threshold_seconds  = 120
}

run "alarm_configuration" {
  command = plan

  assert {
    condition     = aws_cloudwatch_metric_alarm.replica_lag.threshold == 120 && aws_cloudwatch_metric_alarm.replica_lag.comparison_operator == "GreaterThanThreshold" && aws_cloudwatch_metric_alarm.replica_lag.treat_missing_data == "breaching"
    error_message = "The lag alarm must use the configured threshold and treat missing data as breaching."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.replica_lag_unavailable.threshold == 0 && aws_cloudwatch_metric_alarm.replica_lag_unavailable.comparison_operator == "LessThanThreshold" && aws_cloudwatch_metric_alarm.replica_lag_unavailable.treat_missing_data == "notBreaching"
    error_message = "The unavailable alarm must detect negative lag without duplicating missing-data alerts."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.replica_lag.dimensions["DBInstanceIdentifier"] == "example-replica" && aws_cloudwatch_metric_alarm.replica_lag_unavailable.dimensions["DBInstanceIdentifier"] == "example-replica"
    error_message = "Both alarms must monitor the configured replica."
  }

  assert {
    condition     = contains(aws_cloudwatch_metric_alarm.replica_lag.alarm_actions, var.alert_topic_arn) && contains(aws_cloudwatch_metric_alarm.replica_lag_unavailable.alarm_actions, var.alert_topic_arn) && strcontains(aws_cloudwatch_metric_alarm.replica_lag.alarm_description, var.runbook_url) && strcontains(aws_cloudwatch_metric_alarm.replica_lag_unavailable.alarm_description, var.runbook_url)
    error_message = "Both alarms must reference the notification topic and runbook."
  }
}

run "invalid_threshold" {
  command = plan

  variables {
    lag_threshold_seconds = 0
  }

  expect_failures = [var.lag_threshold_seconds]
}
