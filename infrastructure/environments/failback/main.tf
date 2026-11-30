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
  region = var.aws_region
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = "failback"
      ManagedBy   = "terraform"
    }
  }
}

data "aws_db_snapshot" "recovery_copy" {
  db_snapshot_identifier = var.snapshot_identifier
  snapshot_type          = "manual"
}

resource "aws_security_group" "database" {
  name        = "${var.failback_name}-db"
  description = "PostgreSQL access to the isolated failback database"
  vpc_id      = var.vpc_id

  ingress = var.allow_client_access ? [{
    description      = ""
    protocol         = "tcp"
    from_port        = 5432
    to_port          = 5432
    security_groups  = [var.client_security_group_id]
    cidr_blocks      = []
    ipv6_cidr_blocks = []
    prefix_list_ids  = []
    self             = false
  }] : []
}

resource "aws_db_instance" "restored" {
  identifier                          = "${var.failback_name}-db"
  snapshot_identifier                 = var.snapshot_identifier
  instance_class                      = var.instance_class
  db_subnet_group_name                = var.db_subnet_group_name
  vpc_security_group_ids              = [aws_security_group.database.id]
  publicly_accessible                 = false
  storage_encrypted                   = true
  iam_database_authentication_enabled = true
  backup_retention_period             = var.backup_retention_days
  deletion_protection                 = var.deletion_protection
  skip_final_snapshot                 = false
  final_snapshot_identifier           = "${var.failback_name}-final"
  copy_tags_to_snapshot               = true
  auto_minor_version_upgrade          = true
  apply_immediately                   = true

  lifecycle {
    precondition {
      condition     = data.aws_db_snapshot.recovery_copy.encrypted && data.aws_db_snapshot.recovery_copy.engine == "postgres" && data.aws_db_snapshot.recovery_copy.status == "available" && data.aws_db_snapshot.recovery_copy.source_db_snapshot_identifier == var.recovery_snapshot_arn
      error_message = "Failback requires an available, encrypted manual PostgreSQL snapshot copied from the specified recovery snapshot."
    }
  }
}

output "database_identifier" {
  value = aws_db_instance.restored.identifier
}

output "database_endpoint" {
  value = aws_db_instance.restored.address
}
