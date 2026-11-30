terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  backend "s3" {}
}

provider "aws" {
  region = var.primary_region
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = "rehearsal"
      ManagedBy   = "terraform"
    }
  }
}

provider "aws" {
  alias  = "recovery"
  region = var.recovery_region
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = "rehearsal"
      ManagedBy   = "terraform"
    }
  }
}

data "aws_db_snapshot" "source" {
  db_snapshot_identifier = var.source_snapshot_identifier
  snapshot_type          = "manual"
}

resource "aws_security_group" "source" {
  name        = "${var.rehearsal_name}-source-db"
  description = "PostgreSQL access from the rehearsal client security group"
  vpc_id      = var.primary_vpc_id

  ingress = var.fence_source_access ? [] : [{
    description      = ""
    protocol         = "tcp"
    from_port        = 5432
    to_port          = 5432
    security_groups  = [var.primary_client_security_group_id]
    cidr_blocks      = []
    ipv6_cidr_blocks = []
    prefix_list_ids  = []
    self             = false
  }]
}

resource "aws_security_group" "recovery" {
  provider    = aws.recovery
  name        = "${var.rehearsal_name}-recovery-db"
  description = "PostgreSQL access from the rehearsal client security group"
  vpc_id      = var.recovery_vpc_id

  ingress {
    protocol        = "tcp"
    from_port       = 5432
    to_port         = 5432
    security_groups = [var.recovery_client_security_group_id]
  }
}

resource "aws_db_instance" "source" {
  identifier                          = "${var.rehearsal_name}-source"
  snapshot_identifier                 = var.source_snapshot_identifier
  instance_class                      = var.instance_class
  db_subnet_group_name                = var.primary_db_subnet_group_name
  vpc_security_group_ids              = [aws_security_group.source.id]
  publicly_accessible                 = false
  storage_encrypted                   = true
  iam_database_authentication_enabled = true
  backup_retention_period             = var.backup_retention_days
  deletion_protection                 = var.deletion_protection
  skip_final_snapshot                 = false
  final_snapshot_identifier           = "${var.rehearsal_name}-source-final"
  copy_tags_to_snapshot               = true
  auto_minor_version_upgrade          = true
  apply_immediately                   = true

  lifecycle {
    precondition {
      condition     = data.aws_db_snapshot.source.encrypted && data.aws_db_snapshot.source.engine == "postgres" && data.aws_db_snapshot.source.status == "available"
      error_message = "The rehearsal requires an available, encrypted manual PostgreSQL snapshot."
    }
  }
}

resource "aws_db_instance" "recovery" {
  provider                            = aws.recovery
  identifier                          = "${var.rehearsal_name}-recovery"
  replicate_source_db                 = var.promote_recovery ? null : aws_db_instance.source.arn
  instance_class                      = var.instance_class
  db_subnet_group_name                = var.recovery_db_subnet_group_name
  vpc_security_group_ids              = [aws_security_group.recovery.id]
  publicly_accessible                 = false
  storage_encrypted                   = true
  iam_database_authentication_enabled = true
  kms_key_id                          = var.recovery_kms_key_arn
  backup_retention_period             = var.promote_recovery ? var.backup_retention_days : null
  deletion_protection                 = var.deletion_protection
  skip_final_snapshot                 = false
  final_snapshot_identifier           = "${var.rehearsal_name}-recovery-final"
  copy_tags_to_snapshot               = true
  auto_minor_version_upgrade          = true
  apply_immediately                   = true
}

output "source_identifier" {
  value = aws_db_instance.source.identifier
}

output "source_endpoint" {
  value = aws_db_instance.source.address
}

output "recovery_identifier" {
  value = aws_db_instance.recovery.identifier
}

output "recovery_endpoint" {
  value = aws_db_instance.recovery.address
}
