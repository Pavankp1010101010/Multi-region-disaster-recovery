mock_provider "aws" {
  mock_data "aws_db_snapshot" {
    defaults = {
      encrypted                     = true
      engine                        = "postgres"
      status                        = "available"
      source_db_snapshot_identifier = "arn:aws:rds:us-west-2:123456789012:snapshot:example-recovery"
    }
  }
}

variables {
  project_name             = "example"
  aws_region               = "us-east-1"
  failback_name            = "example-failback"
  snapshot_identifier      = "example-recovery-copy"
  recovery_snapshot_arn    = "arn:aws:rds:us-west-2:123456789012:snapshot:example-recovery"
  vpc_id                   = "vpc-example"
  db_subnet_group_name     = "example-subnets"
  client_security_group_id = "sg-example-client"
  backup_retention_days    = 7
}

run "safe_defaults" {
  command = plan
  assert {
    condition     = length(aws_security_group.database.ingress) == 0 && !aws_db_instance.restored.publicly_accessible && aws_db_instance.restored.storage_encrypted && aws_db_instance.restored.deletion_protection && !aws_db_instance.restored.skip_final_snapshot
    error_message = "Failback must be private, encrypted, protected and closed to clients by default."
  }
  assert {
    condition     = aws_db_instance.restored.snapshot_identifier == var.snapshot_identifier && aws_db_instance.restored.backup_retention_period == 7 && aws_db_instance.restored.iam_database_authentication_enabled
    error_message = "Failback must restore the requested snapshot with backups and IAM authentication."
  }
}

run "explicit_client_access" {
  command = plan
  variables {
    allow_client_access = true
  }
  assert {
    condition     = length(aws_security_group.database.ingress) == 1 && one(aws_security_group.database.ingress).from_port == 5432 && one(aws_security_group.database.ingress).to_port == 5432 && one(aws_security_group.database.ingress).security_groups == toset([var.client_security_group_id])
    error_message = "Client access must be limited to the configured security group on PostgreSQL."
  }
}

run "wrong_snapshot_lineage" {
  command = plan
  override_data {
    target = data.aws_db_snapshot.recovery_copy
    values = {
      encrypted                     = true
      engine                        = "postgres"
      status                        = "available"
      source_db_snapshot_identifier = "arn:aws:rds:us-west-2:123456789012:snapshot:other"
    }
  }
  expect_failures = [aws_db_instance.restored]
}

run "zero_retention_rejected" {
  command = plan
  variables {
    backup_retention_days = 0
  }
  expect_failures = [var.backup_retention_days]
}
