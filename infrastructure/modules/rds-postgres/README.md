# rds-postgres

Provisions a single Amazon RDS for PostgreSQL instance, either as a standalone primary (`is_replica = false`) or as a cross-region read replica of an existing primary (`is_replica = true`).

## Design

- Private, VPC-only access: the security group only allows inbound Postgres traffic from within the instance's own VPC CIDR — never the public internet.
- Storage encrypted at rest with a dedicated, customer-managed KMS key.
- Automated backups enabled by default (`backup_retention_days`, default 7) — required for an instance to be usable as a cross-region replication source.
- Connection details (host/port/database/username, and password for a primary) stored in AWS Secrets Manager, never in Terraform state alone or in Git.
- `multi_az` and `deletion_protection` default to `false` to keep portfolio/demo cost and teardown simple — see [docs/decisions/LIMITATIONS.md](../../../docs/decisions/LIMITATIONS.md). Enable both for anything beyond a demo.

## Read replica notes

- A read replica inherits the source instance's engine, engine version, database(s), and master user — only `replicate_source_db` (the source's full ARN, required for cross-region) is relevant; `database_name`/`master_username` on a replica are informational only (used for the Secrets Manager entry so callers know what to connect as).
- The replica's own Secrets Manager secret intentionally does not duplicate the master password — retrieve it from the **primary's** secret instead.
- A read replica only accepts read queries. Application configuration pointed at a replica must not attempt schema migrations, seed data, or any other write (see [platform/README.md](../../../platform/README.md) for how the demo app's Helm values account for this).

## Inputs / Outputs

See [variables.tf](variables.tf) and [outputs.tf](outputs.tf).
