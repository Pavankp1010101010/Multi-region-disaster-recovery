mock_provider "aws" {
  mock_data "aws_lb" {
    defaults = {
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/example/123"
      arn_suffix = "app/example/123"
    }
  }
  mock_data "aws_lb_target_group" {
    defaults = {
      arn_suffix         = "targetgroup/example/456"
      load_balancer_arns = ["arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/example/123"]
    }
  }
  mock_data "aws_region" {
    defaults = {
      name = "us-east-1"
    }
  }
}

variables {
  project_name                = "example"
  environment                 = "primary"
  load_balancer_name          = "example-lb"
  target_group_name           = "example-targets"
  node_autoscaling_group_name = "example-node-group"
  alert_topic_arn             = "arn:aws:sns:us-east-1:123456789012:example-primary-alerts"
  runbook_url                 = "https://example.com/runbook"
}

run "alarm_configuration" {
  command = plan

  assert {
    condition     = aws_cloudwatch_metric_alarm.healthy_targets.threshold == 1 && aws_cloudwatch_metric_alarm.healthy_targets.statistic == "Maximum" && aws_cloudwatch_metric_alarm.healthy_targets.treat_missing_data == "breaching" && aws_cloudwatch_metric_alarm.healthy_targets.dimensions["TargetGroup"] == "targetgroup/example/456"
    error_message = "The target alarm must monitor the chosen target group and report missing data."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.server_errors.threshold == 5 && aws_cloudwatch_metric_alarm.server_errors.treat_missing_data == "notBreaching" && length(aws_cloudwatch_metric_alarm.server_errors.metric_query) == 3
    error_message = "The error alarm must combine target and load balancer errors without alarming on idle traffic."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.latency.extended_statistic == "p95" && aws_cloudwatch_metric_alarm.latency.threshold == 2 && aws_cloudwatch_metric_alarm.latency.treat_missing_data == "notBreaching"
    error_message = "The latency alarm must use p95 and handle idle traffic."
  }

  assert {
    condition     = alltrue([for alarm in [aws_cloudwatch_metric_alarm.healthy_targets, aws_cloudwatch_metric_alarm.server_errors, aws_cloudwatch_metric_alarm.latency, aws_cloudwatch_metric_alarm.node_capacity] : contains(alarm.alarm_actions, var.alert_topic_arn) && strcontains(alarm.alarm_description, var.runbook_url)])
    error_message = "Every service alarm must include the alert topic and runbook."
  }

  assert {
    condition     = length(jsondecode(aws_cloudwatch_dashboard.service.dashboard_body).widgets) == 5
    error_message = "The service dashboard must include health, errors, request and latency widgets."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.node_capacity.treat_missing_data == "breaching" && aws_cloudwatch_metric_alarm.node_capacity.evaluation_periods == 5 && length(aws_cloudwatch_metric_alarm.node_capacity.metric_query) == 3
    error_message = "The node capacity alarm must detect sustained shortfall or missing metrics."
  }

  assert {
    condition     = one([for query in aws_cloudwatch_metric_alarm.node_capacity.metric_query : query.expression if query.id == "shortfall"]) == "IF(FILL(desired, -1) < 0, 1, IF(FILL(inservice, -1) < 0, 1, IF(desired > inservice, 1, 0)))"
    error_message = "Missing individual node-capacity series must be detected instead of treated as zero."
  }

  assert {
    condition     = contains([for metric in jsondecode(aws_cloudwatch_dashboard.service.dashboard_body).widgets[2].properties.metrics : metric[1]], "HTTPCode_Target_2XX_Count")
    error_message = "The request dashboard must include successful target responses."
  }
}

run "invalid_latency" {
  command = plan

  variables {
    latency_threshold_seconds = 0
  }

  expect_failures = [var.latency_threshold_seconds]
}

run "target_group_not_attached" {
  command = plan

  override_data {
    target = data.aws_lb_target_group.service
    values = {
      arn_suffix         = "targetgroup/other/456"
      load_balancer_arns = []
    }
  }

  expect_failures = [aws_cloudwatch_metric_alarm.healthy_targets]
}
