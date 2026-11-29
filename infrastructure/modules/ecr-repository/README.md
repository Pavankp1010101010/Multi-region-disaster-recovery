# ecr-repository

Creates a single ECR repository with image scanning on push, KMS encryption, immutable tags, and a lifecycle policy that expires untagged images after a configurable number of days.

Cross-region replication is configured separately in Stage 5 ([docs/decisions](../../../docs/decisions/README.md)); this module only creates the repository itself.

## Inputs / Outputs

See [main.tf](main.tf).
