terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "project_name" {
  type = string
}

variable "github_repository" {
  description = "GitHub owner/repository permitted to assume the role."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository must be an owner/repository pair."
  }
}

variable "github_branch" {
  description = "Exact branch allowed to assume the role."
  type        = string
  default     = "main"

  validation {
    condition     = length(trimspace(var.github_branch)) > 0 && !strcontains(var.github_branch, "*") && !strcontains(var.github_branch, "?")
    error_message = "github_branch must be a non-empty literal branch name."
  }
}

variable "github_owner_id" {
  description = "Immutable GitHub owner ID when the repository uses immutable OIDC subjects; otherwise null."
  type        = string
  default     = null

  validation {
    condition     = var.github_owner_id == null ? var.github_repository_id == null : can(regex("^[0-9]+$", var.github_owner_id)) && var.github_repository_id != null
    error_message = "Provide both GitHub IDs as numeric strings, or leave both null for legacy OIDC subjects."
  }
}

variable "github_repository_id" {
  description = "Immutable GitHub repository ID when the repository uses immutable OIDC subjects; otherwise null."
  type        = string
  default     = null

  validation {
    condition     = var.github_repository_id == null ? true : can(regex("^[0-9]+$", var.github_repository_id))
    error_message = "github_repository_id must be null or a numeric string."
  }
}

variable "manage_oidc_provider" {
  description = "Create the account-wide GitHub OIDC provider. Leave false when it already exists."
  type        = bool
  default     = false
}

variable "primary_repository_arn" {
  type = string
}

variable "recovery_repository_arn" {
  type = string
}

variable "enable_image_readiness_metrics" {
  description = "Allow the repository workflow to publish image readiness metrics in the recovery region."
  type        = bool
  default     = false
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.manage_oidc_provider ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

locals {
  oidc_provider_arn = var.manage_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/token.actions.githubusercontent.com"
  subject_repository = var.github_owner_id == null ? var.github_repository : format(
    "%s@%s/%s@%s",
    split("/", var.github_repository)[0],
    var.github_owner_id,
    split("/", var.github_repository)[1],
    var.github_repository_id,
  )
}

data "aws_iam_policy_document" "trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${local.subject_repository}:ref:refs/heads/${var.github_branch}"]
    }
  }
}

resource "aws_iam_role" "publisher" {
  name               = "${var.project_name}-github-image-publisher"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

data "aws_iam_policy_document" "publisher" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [var.primary_repository_arn]
  }

  statement {
    actions   = ["ecr:DescribeImages"]
    resources = [var.primary_repository_arn, var.recovery_repository_arn]
  }

  dynamic "statement" {
    for_each = var.enable_image_readiness_metrics ? [1] : []
    content {
      actions   = ["cloudwatch:PutMetricData"]
      resources = ["*"]
      condition {
        test     = "StringEquals"
        variable = "cloudwatch:namespace"
        values   = ["MultiRegionDR/ImageReadiness"]
      }
      condition {
        test     = "StringEquals"
        variable = "aws:RequestedRegion"
        values   = [split(":", var.recovery_repository_arn)[3]]
      }
    }
  }
}

resource "aws_iam_role_policy" "publisher" {
  name   = "publish-and-check-replication"
  role   = aws_iam_role.publisher.id
  policy = data.aws_iam_policy_document.publisher.json
}

output "role_arn" {
  value = aws_iam_role.publisher.arn
}
