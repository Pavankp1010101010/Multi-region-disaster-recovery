mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      name = "us-east-1"
    }
  }
}

variables {
  project_name    = "example"
  environment     = "primary"
  endpoints       = { primary = "primary.example.com", recovery = "recovery.example.com" }
  alert_topic_arn = "arn:aws:sns:us-east-1:123456789012:example-primary-alerts"
  runbook_url     = "https://example.com/runbook"
}

run "both_endpoints" {
  command = apply

  assert {
    condition     = length(aws_route53_health_check.readiness) == 2 && alltrue([for check in values(aws_route53_health_check.readiness) : check.resource_path == "/readyz" && check.type == "HTTP" && check.failure_threshold == 3])
    error_message = "Both endpoints must use the application readiness path."
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.readiness) == 2 && alltrue([for alarm in values(aws_cloudwatch_metric_alarm.readiness) : alarm.namespace == "AWS/Route53" && alarm.metric_name == "HealthCheckStatus" && alarm.treat_missing_data == "breaching" && contains(alarm.alarm_actions, var.alert_topic_arn) && strcontains(alarm.alarm_description, var.runbook_url)])
    error_message = "Each readiness alarm must detect unhealthy or missing data and include the action and runbook."
  }

  assert {
    condition     = length(jsondecode(aws_cloudwatch_dashboard.readiness.dashboard_body).widgets[1].properties.metrics) == 2
    error_message = "The dashboard must show both regional readiness checks."
  }
}

run "invalid_host" {
  command = plan
  variables {
    endpoints = { primary = "http://example.com/readyz" }
  }
  expect_failures = [var.endpoints]
}

run "wrong_region" {
  command = plan
  override_data {
    target = data.aws_region.current
    values = { name = "us-west-2" }
  }
  expect_failures = [aws_cloudwatch_metric_alarm.readiness["primary"], aws_cloudwatch_metric_alarm.readiness["recovery"]]
}
