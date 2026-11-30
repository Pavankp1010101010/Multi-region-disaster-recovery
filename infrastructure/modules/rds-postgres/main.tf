locals {
  identifier = "${var.project_name}-${var.environment}-db"
  common_tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  })
}

resource "aws_db_subnet_group" "this" {
  name       = "${local.identifier}-subnet-group"
  subnet_ids = var.private_subnet_ids
  tags       = local.common_tags
}

resource "aws_security_group" "db" {
  name        = "${local.identifier}-sg"
  description = "Allow Postgres access only from within the VPC (e.g. EKS worker nodes)."
  vpc_id      = var.vpc_id

  ingress {
    description = "Postgres from within the VPC"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr_block]
  }

  egress {
    # RDS does not need general internet egress; restricting to the
    # instance's own VPC is sufficient (AWS API calls for snapshots/backups
    # happen via the control plane, not from within this security group).
    description = "Outbound within the VPC only"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr_block]
  }

  tags = merge(local.common_tags, {
    Name = "${local.identifier}-sg"
  })
}

resource "aws_kms_key" "db" {
  description             = "Encrypts the ${local.identifier} RDS instance's storage at rest."
  enable_key_rotation     = true
  deletion_window_in_days = 30
  tags                    = local.common_tags
}

resource "aws_kms_alias" "db" {
  name          = "alias/${local.identifier}"
  target_key_id = aws_kms_key.db.key_id
}

# Only generated/used when creating a standalone primary; a read replica
# inherits the source instance's master credentials and does not accept its
# own master_password.
resource "random_password" "master" {
  count            = var.is_replica ? 0 : 1
  length           = 32
  special          = true
  override_special = "!#$%^&*()-_=+[]{}<>:?"
}

resource "aws_db_instance" "this" {
  identifier = local.identifier

  # --- Replica-specific vs. primary-specific configuration ---
  replicate_source_db = var.is_replica ? var.replicate_source_db : null
  db_name             = var.is_replica ? null : var.database_name
  username            = var.is_replica ? null : var.master_username
  password            = var.is_replica ? null : random_password.master[0].result
  engine              = var.is_replica ? null : "postgres"
  engine_version      = var.is_replica ? null : var.engine_version

  instance_class    = var.instance_class
  allocated_storage = var.allocated_storage_gb
  storage_type      = "gp3"
  storage_encrypted = true
  kms_key_id        = aws_kms_key.db.arn

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false

  backup_retention_period   = var.is_replica ? null : var.backup_retention_days
  multi_az                  = var.multi_az
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${local.identifier}-final-${formatdate("YYYYMMDDhhmmss", timestamp())}"

  # Enables the option to authenticate via IAM tokens in addition to the
  # master password; does not force its use.
  iam_database_authentication_enabled = true

  auto_minor_version_upgrade = true
  apply_immediately          = true

  tags = merge(local.common_tags, {
    Name = local.identifier
  })

  lifecycle {
    ignore_changes = [final_snapshot_identifier]
  }
}

# --- Secrets Manager: connection details ---
# Stored here (not in Git) so the application can retrieve them via a
# Kubernetes External Secret / IRSA-authenticated SDK call, or be copied
# once into a Kubernetes Secret as documented in platform/README.md.
resource "aws_secretsmanager_secret" "db_connection" {
  name        = "${local.identifier}-connection"
  description = "Connection details for ${local.identifier}."
  kms_key_id  = aws_kms_key.db.arn
  tags        = local.common_tags

  dynamic "replica" {
    for_each = var.secret_replica_region == null ? [] : [var.secret_replica_region]
    content {
      region = replica.value
    }
  }
}

resource "aws_secretsmanager_secret_version" "db_connection" {
  secret_id = aws_secretsmanager_secret.db_connection.id
  secret_string = jsonencode({
    host     = aws_db_instance.this.address
    port     = aws_db_instance.this.port
    database = var.is_replica ? var.database_name : var.database_name
    username = var.is_replica ? var.master_username : var.master_username
    password = var.is_replica ? null : random_password.master[0].result
    # Read replicas share the source's master credentials; the password
    # itself is omitted from this connection secret. The primary's secret
    # can optionally be replicated separately to the recovery region.
    note = var.is_replica ? "Read replica shares master credentials with the source (primary) instance. Retrieve the password from the primary's Secrets Manager secret, not here." : null
  })
}
