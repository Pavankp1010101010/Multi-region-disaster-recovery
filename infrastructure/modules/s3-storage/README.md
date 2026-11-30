# s3-storage

Creates a single, versioned, KMS-encrypted S3 bucket for application object data (e.g. user-uploaded files), with optional cross-region replication and an optional IRSA role so an application pod can read/write it directly without static credentials.

## Design

- Versioning is always enabled — required both for cross-region replication and as a basic protection against accidental overwrite/delete.
- Public access is fully blocked; the bucket is only reachable via IAM-authenticated requests (application IRSA role, or your own AWS credentials).
- A lifecycle rule expires noncurrent (overwritten/deleted) object versions after `noncurrent_version_expiration_days` (default 30) to control storage cost on an otherwise append-only versioned bucket.

## Cross-region replication

Set `is_replication_source = true` on the **primary** bucket, pointing `replication_destination_bucket_arn`/`replication_destination_kms_key_arn` at the **recovery** bucket's outputs. The recovery bucket itself needs no special configuration beyond existing (versioning is already on by default in this module) — replication is configured entirely on the source side.

## Application access (IRSA)

Set `create_app_access_role = true` with the cluster's `oidc_provider_arn`/`oidc_provider_url` (from the `eks-cluster` module) and the application's namespace/service account name to create a scoped IAM role the application can assume via IRSA — no access keys needed. Annotate the Kubernetes service account with the resulting `app_access_role_arn` output.

## Inputs / Outputs

See [variables.tf](variables.tf) and [outputs.tf](outputs.tf).
