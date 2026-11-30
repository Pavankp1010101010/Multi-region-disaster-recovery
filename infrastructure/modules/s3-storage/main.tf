locals {
  bucket_name = "${var.project_name}-${var.environment}-files-${random_id.suffix.hex}"
  common_tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  })
}

resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_kms_key" "this" {
  description             = "Encrypts the ${local.bucket_name} S3 bucket."
  enable_key_rotation     = true
  deletion_window_in_days = 30
  tags                    = local.common_tags
}

resource "aws_kms_alias" "this" {
  name          = "alias/${local.bucket_name}"
  target_key_id = aws_kms_key.this.key_id
}

resource "aws_s3_bucket" "this" {
  bucket = local.bucket_name
  tags   = local.common_tags
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id
  # Versioning must be enabled for cross-region replication, on both the
  # source and destination bucket.
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "expire-noncurrent-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_version_expiration_days
    }
  }

  # Lifecycle configuration requires versioning to already be configured.
  depends_on = [aws_s3_bucket_versioning.this]
}

# --- Cross-region replication (source side only) ---
data "aws_iam_policy_document" "replication_assume_role" {
  count = var.is_replication_source ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "replication" {
  count              = var.is_replication_source ? 1 : 0
  name               = "${local.bucket_name}-replication-role"
  assume_role_policy = data.aws_iam_policy_document.replication_assume_role[0].json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "replication" {
  count = var.is_replication_source ? 1 : 0

  statement {
    effect    = "Allow"
    actions   = ["s3:GetReplicationConfiguration", "s3:ListBucket"]
    resources = [aws_s3_bucket.this.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging",
    ]
    resources = ["${aws_s3_bucket.this.arn}/*"]
  }

  statement {
    effect    = "Allow"
    actions   = ["s3:ReplicateObject", "s3:ReplicateDelete", "s3:ReplicateTags"]
    resources = ["${var.replication_destination_bucket_arn}/*"]
  }

  statement {
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [aws_kms_key.this.arn]
  }

  statement {
    effect    = "Allow"
    actions   = ["kms:Encrypt"]
    resources = [var.replication_destination_kms_key_arn]
  }
}

resource "aws_iam_role_policy" "replication" {
  count  = var.is_replication_source ? 1 : 0
  name   = "${local.bucket_name}-replication-policy"
  role   = aws_iam_role.replication[0].id
  policy = data.aws_iam_policy_document.replication[0].json
}

resource "aws_s3_bucket_replication_configuration" "this" {
  count      = var.is_replication_source ? 1 : 0
  bucket     = aws_s3_bucket.this.id
  role       = aws_iam_role.replication[0].arn
  depends_on = [aws_s3_bucket_versioning.this]

  rule {
    id       = "replicate-all-objects"
    status   = "Enabled"
    priority = var.enable_replication_metrics ? 1 : null

    dynamic "filter" {
      for_each = var.enable_replication_metrics ? [1] : []
      content {}
    }

    dynamic "delete_marker_replication" {
      for_each = var.enable_replication_metrics ? [1] : []
      content {
        status = "Enabled"
      }
    }

    destination {
      bucket        = var.replication_destination_bucket_arn
      storage_class = "STANDARD"

      encryption_configuration {
        replica_kms_key_id = var.replication_destination_kms_key_arn
      }

      dynamic "metrics" {
        for_each = var.enable_replication_metrics ? [1] : []
        content {
          status = "Enabled"
        }
      }
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }
  }
}

# --- Optional IRSA role for the application to read/write this bucket ---
data "aws_iam_policy_document" "app_access_assume_role" {
  count = var.create_app_access_role ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:${var.app_namespace}:${var.app_service_account_name}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app_access" {
  count              = var.create_app_access_role ? 1 : 0
  name               = "${local.bucket_name}-app-access-role"
  assume_role_policy = data.aws_iam_policy_document.app_access_assume_role[0].json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "app_access" {
  count = var.create_app_access_role ? 1 : 0

  statement {
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.this.arn]
  }

  statement {
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.this.arn}/*"]
  }

  statement {
    effect    = "Allow"
    actions   = ["kms:Encrypt", "kms:Decrypt", "kms:GenerateDataKey"]
    resources = [aws_kms_key.this.arn]
  }
}

resource "aws_iam_role_policy" "app_access" {
  count  = var.create_app_access_role ? 1 : 0
  name   = "${local.bucket_name}-app-access-policy"
  role   = aws_iam_role.app_access[0].id
  policy = data.aws_iam_policy_document.app_access[0].json
}
