mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      name = "us-west-2"
    }
  }
}

variables {
  project_name               = "example"
  environment                = "recovery"
  load_balancer              = "app/example/123"
  target_group               = "targetgroup/example/456"
  autoscaling_group          = "example-nodes"
  database                   = "example-db"
  source_bucket              = "example-source"
  destination_bucket         = "example-destination"
  repository_name            = "example-app"
  cluster_name               = "example-recovery"
  readiness_health_check_ids = { primary = "health-1", recovery = "health-2" }
}

run "overview_metrics" {
  command = plan
  assert {
    condition     = length(jsondecode(aws_cloudwatch_dashboard.recovery.dashboard_body).widgets) == 10 && jsondecode(aws_cloudwatch_dashboard.recovery.dashboard_body).widgets[9].properties.metrics[0][1] == "NodesReady"
    error_message = "The overview must include readiness, targets, nodes, database, S3, image and request widgets."
  }
  assert {
    condition     = jsondecode(aws_cloudwatch_dashboard.recovery.dashboard_body).widgets[1].properties.region == "us-east-1" && length(jsondecode(aws_cloudwatch_dashboard.recovery.dashboard_body).widgets[1].properties.metrics) == 2 && jsondecode(aws_cloudwatch_dashboard.recovery.dashboard_body).widgets[7].properties.metrics[0][1] == "ImageAvailable"
    error_message = "The overview must use the Route 53 metric region and recovery image verifier metric."
  }
}

run "missing_readiness_checks" {
  command = plan
  variables {
    readiness_health_check_ids = {}
  }
  expect_failures = [var.readiness_health_check_ids]
}

run "cluster_image_metric" {
  command = plan
  variables {
    image_check_period = 60
    image_verifier     = "Kubernetes"
  }
  assert {
    condition     = jsondecode(aws_cloudwatch_dashboard.recovery.dashboard_body).widgets[7].properties.period == 60 && contains(jsondecode(aws_cloudwatch_dashboard.recovery.dashboard_body).widgets[7].properties.metrics[0], "Kubernetes")
    error_message = "The dashboard must select the in-cluster image heartbeat series."
  }
}
