# GitHub Actions image publisher identity

This module creates an IAM role trusted only by the specified GitHub repository's exact branch and the `sts.amazonaws.com` OIDC audience. It can push to the primary ECR repository and check image digests in the primary and recovery repositories. `ecr:GetAuthorizationToken` requires a wildcard resource; repository operations are scoped to the relevant repositories. The role cannot deploy to Kubernetes or change infrastructure.

The GitHub OIDC provider is account-wide. Set `manage_oidc_provider` only when this Terraform configuration should create and own it; leave it false if another stack already manages it. Do not remove a shared provider while other roles depend on it. If using an existing provider, ensure it accepts the `sts.amazonaws.com` audience.
