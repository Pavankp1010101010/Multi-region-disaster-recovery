# GitHub Actions image publisher identity

This module creates an IAM role trusted only by the specified GitHub repository's exact branch and the `sts.amazonaws.com` OIDC audience. It can push to the primary ECR repository and check image digests in the primary and recovery repositories. `ecr:GetAuthorizationToken` requires a wildcard resource; repository operations are scoped to the relevant repositories. The role cannot deploy to Kubernetes or change infrastructure.

GitHub supports both legacy and immutable OIDC subject formats. For immutable subjects, set both `github_owner_id` and `github_repository_id` to the numeric IDs from GitHub; for the legacy format, leave both null. Use the actual subject format for your repository, and update the trust configuration if it changes. See [GitHub's OIDC reference](https://docs.github.com/en/actions/reference/security/oidc).

The GitHub OIDC provider is account-wide. Set `manage_oidc_provider` only when this Terraform configuration should create and own it; leave it false if another stack already manages it. Do not remove a shared provider while other roles depend on it. If using an existing provider, ensure it accepts the `sts.amazonaws.com` audience.
