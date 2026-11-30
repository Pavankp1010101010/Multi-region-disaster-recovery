mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}
mock_provider "random" {}

variables {
  project_name                        = "example"
  environment                         = "primary"
  is_replication_source               = true
  replication_destination_bucket_arn  = "arn:aws:s3:::example-recovery-bucket"
  replication_destination_kms_key_arn = "arn:aws:kms:us-west-2:123456789012:key/example"
}

run "legacy_rule_without_metrics" {
  command = plan

  assert {
    condition     = length(aws_s3_bucket_replication_configuration.this[0].rule[0].filter) == 0 && length(aws_s3_bucket_replication_configuration.this[0].rule[0].destination[0].metrics) == 0
    error_message = "The default must preserve the legacy rule without replication metrics."
  }
}

run "v2_metrics_preserve_delete_markers" {
  command = plan

  variables {
    enable_replication_metrics = true
  }

  assert {
    condition     = length(aws_s3_bucket_replication_configuration.this[0].rule[0].filter) == 1 && aws_s3_bucket_replication_configuration.this[0].rule[0].delete_marker_replication[0].status == "Enabled" && aws_s3_bucket_replication_configuration.this[0].rule[0].destination[0].metrics[0].status == "Enabled"
    error_message = "The metrics-enabled V2 rule must match all objects and replicate delete markers."
  }

  assert {
    condition     = aws_s3_bucket_replication_configuration.this[0].rule[0].destination[0].bucket == var.replication_destination_bucket_arn && aws_s3_bucket_replication_configuration.this[0].rule[0].destination[0].encryption_configuration[0].replica_kms_key_id == var.replication_destination_kms_key_arn
    error_message = "The metrics-enabled rule must retain the configured destination and encryption key."
  }
}
