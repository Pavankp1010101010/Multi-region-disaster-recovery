mock_provider "aws" {
  mock_resource "aws_db_instance" {
    override_during = plan
    defaults = {
      arn = "arn:aws:rds:us-east-1:123456789012:db:isolated-source"
    }
  }
  mock_data "aws_db_snapshot" {
    defaults = {
      encrypted = true
      engine    = "postgres"
      status    = "available"
    }
  }
}
mock_provider "aws" {
  alias = "recovery"
}

run "reject_unencrypted_snapshot" {
  command = plan
  override_data {
    target = data.aws_db_snapshot.source
    values = {
      encrypted = false
      engine    = "postgres"
      status    = "available"
    }
  }
  expect_failures = [aws_db_instance.source]
}

variables {
  project_name                      = "example"
  rehearsal_name                    = "example-drill"
  primary_region                    = "us-east-1"
  recovery_region                   = "us-west-2"
  source_snapshot_identifier        = "example-snapshot"
  primary_db_subnet_group_name      = "primary-subnets"
  primary_vpc_id                    = "vpc-primary"
  primary_client_security_group_id  = "sg-primary-client"
  recovery_db_subnet_group_name     = "recovery-subnets"
  recovery_vpc_id                   = "vpc-recovery"
  recovery_client_security_group_id = "sg-recovery-client"
  recovery_kms_key_arn              = "arn:aws:kms:us-west-2:123456789012:key/example"
  backup_retention_days             = 7
  fence_source_access               = false
  promote_recovery                  = false
  deletion_protection               = true
}

run "isolated_defaults" {
  command = plan
  assert {
    condition     = aws_db_instance.source.snapshot_identifier == var.source_snapshot_identifier && aws_db_instance.source.identifier != aws_db_instance.recovery.identifier
    error_message = "The source must be restored independently and the two databases must be distinct."
  }
  assert {
    condition     = data.aws_db_snapshot.source.snapshot_type == "manual"
    error_message = "The source snapshot lookup must require a manual snapshot."
  }
  assert {
    condition     = !aws_db_instance.source.publicly_accessible && !aws_db_instance.recovery.publicly_accessible && aws_db_instance.source.deletion_protection && aws_db_instance.recovery.deletion_protection && !aws_db_instance.source.skip_final_snapshot && !aws_db_instance.recovery.skip_final_snapshot
    error_message = "Both rehearsal databases must be private and protected against accidental deletion."
  }
  assert {
    condition     = aws_db_instance.source.iam_database_authentication_enabled && aws_db_instance.recovery.iam_database_authentication_enabled
    error_message = "Both rehearsal databases must support IAM database authentication."
  }
  assert {
    condition     = aws_db_instance.recovery.replicate_source_db == aws_db_instance.source.arn && aws_db_instance.recovery.storage_encrypted
    error_message = "The recovery database must be an encrypted replica of the isolated source."
  }
  assert {
    condition     = aws_db_instance.source.backup_retention_period == 7
    error_message = "The isolated source must retain automated backups for seven days."
  }
  assert {
    condition = (
      length(aws_security_group.source.ingress) == 1 &&
      one(aws_security_group.source.ingress).from_port == 5432 &&
      one(aws_security_group.source.ingress).to_port == 5432 &&
      one(aws_security_group.source.ingress).security_groups == toset([var.primary_client_security_group_id]) &&
      length(aws_security_group.recovery.ingress) == 1 &&
      one(aws_security_group.recovery.ingress).from_port == 5432 &&
      one(aws_security_group.recovery.ingress).to_port == 5432 &&
      one(aws_security_group.recovery.ingress).security_groups == toset([var.recovery_client_security_group_id])
    )
    error_message = "Each database security group must allow only its designated client group on PostgreSQL."
  }
}

run "invalid_name" {
  command = plan
  variables {
    rehearsal_name = "INVALID"
  }
  expect_failures = [var.rehearsal_name]
}

run "same_region_rejected" {
  command = plan
  variables {
    recovery_region = "us-east-1"
  }
  expect_failures = [var.recovery_region]
}

run "zero_retention_rejected" {
  command = plan
  variables {
    backup_retention_days = 0
  }
  expect_failures = [var.backup_retention_days]
}

run "account_limited_retention" {
  command = plan
  variables {
    backup_retention_days = 1
    promote_recovery      = true
  }
  assert {
    condition     = aws_db_instance.source.backup_retention_period == 1 && aws_db_instance.recovery.backup_retention_period == 1
    error_message = "An explicitly selected one-day account limit must apply to the source and promoted recovery instance."
  }
}

run "source_network_fence" {
  command = plan
  variables {
    fence_source_access = true
  }
  assert {
    condition     = length(aws_security_group.source.ingress) == 0 && length(aws_security_group.recovery.ingress) == 1
    error_message = "The source fence must remove only isolated source client ingress."
  }
}

run "promotion_configuration" {
  command = plan
  variables {
    promote_recovery = true
  }
  assert {
    condition     = aws_db_instance.recovery.replicate_source_db == null && aws_db_instance.recovery.backup_retention_period == 7 && aws_db_instance.recovery.deletion_protection
    error_message = "Promoting the isolated replica must retain protection and enable backups."
  }
}
