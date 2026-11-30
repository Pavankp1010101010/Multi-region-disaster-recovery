# Infrastructure (Terraform)

Terraform code for this project's regional infrastructure: networking (VPC/subnets/NAT), IAM roles, EKS clusters, ECR repositories with cross-region replication, RDS PostgreSQL (primary + cross-region read replica), S3 object storage with cross-region replication, the remote state backend, and an account-wide budget alert.

## Layout

```text
infrastructure/
├── bootstrap/
│   └── state-backend/     # Creates the S3 bucket used for remote state. Apply this first, once.
├── modules/
│   ├── networking/         # Reusable VPC/subnet/NAT/flow-logs module, used by both environments
│   ├── iam-cluster-roles/  # Reusable EKS cluster/node IAM role module
│   ├── eks-cluster/        # EKS cluster + managed node group + IRSA plumbing
│   ├── ecr-repository/     # Container image repository
│   ├── github-actions-identity/ # Repository- and branch-scoped OIDC publisher role
│   ├── rds-postgres/       # RDS PostgreSQL primary or cross-region read replica
│   ├── s3-storage/         # Versioned, encrypted S3 bucket with optional cross-region replication and app IRSA access
│   ├── alert-notifications/ # Regional encrypted SNS topic and email subscriptions
│   ├── replica-observability/ # Recovery RDS replica lag and missing-data alarms
│   ├── service-observability/ # Regional ALB alarms and service dashboard
│   ├── s3-replication-observability/ # Regional S3 replication alarms and dashboards
│   ├── readiness-observability/ # External readiness checks and alarms
│   ├── image-readiness-observability/ # Recovery image verification alarm
│   ├── recovery-dashboard/ # Combined recovery overview
│   └── budget-alert/       # AWS Budgets cost notification
└── environments/
    ├── primary/             # Primary region root module (all of the above except rds-postgres/s3-storage replica/destination mode)
    └── recovery/            # Recovery region root module (reads primary's state to wire up the read replica)
```

## First-time setup (per AWS account)

1. **Bootstrap the state backend** (once):

   ```powershell
   cd infrastructure/bootstrap/state-backend
   cp terraform.tfvars.example terraform.tfvars   # edit for your account/region
   terraform init
   terraform plan
   terraform apply
   ```

   Note the `state_bucket_name` output.

2. **Initialize and apply the primary environment**, supplying the bucket name from step 1:

   ```powershell
   cd infrastructure/environments/primary
   cp terraform.tfvars.example terraform.tfvars        # edit for your account/region
   cp backend.hcl.example backend.hcl                   # fill in bucket (and region/key if changed)
   terraform init -backend-config=backend.hcl
   terraform plan
   terraform apply
   ```

3. **Initialize and apply the recovery environment.** This reads the primary environment's state (for the RDS replica source ARN), so apply primary first. Set `primary_state_bucket`/`primary_state_region` in `terraform.tfvars` to match the bucket from step 1.

   ```powershell
   cd infrastructure/environments/recovery
   cp terraform.tfvars.example terraform.tfvars
   cp backend.hcl.example backend.hcl
   terraform init -backend-config=backend.hcl
   terraform plan
   terraform apply
   ```

4. **(Optional) Enable S3 cross-region replication.** Recovery's bucket must exist first (step 3), so this is a second pass on primary: set `enable_s3_replication = true` and `recovery_state_bucket`/`recovery_state_region` in primary's `terraform.tfvars`, then `terraform apply` primary again. Leaving `enable_s3_replication = false` (the default) still creates both buckets — only the cross-region replication rule itself is deferred.

For a separate database failover test, see the optional [isolated rehearsal stack](environments/rehearsal/README.md). It creates additional billable databases and does not by itself implement an application or failback exercise.

The optional [isolated failback restore stack](environments/failback/README.md) restores a new primary-region database from a copied recovery snapshot. It does not reconcile S3 or move traffic; the end-to-end failback procedure remains unverified.

To publish S3 replication metrics, set `enable_s3_replication_metrics = true` on primary after replication is enabled. AWS requires the newer V2 replication rule for metrics, so enabling this option converts the legacy rule to an all-object V2 rule and explicitly enables delete-marker replication. Inspect the plan and test object and delete-marker replication after the change; review the migration for your own workload before applying. S3 does not replicate permanent deletion of specific object versions, and lifecycle-generated delete markers are not replicated by this V2 rule. Disabling the option returns the configuration to the legacy rule; review that transition as well. Metrics are billed as CloudWatch custom metrics, are delivered on a best-effort basis, and do not provide S3 Replication Time Control or an SLA.

After enabling metrics and regional notification topics, enable `enable_s3_replication_observability` in each region. The primary alarm monitors failed operations in the source region; the recovery alarm monitors destination-region replication latency and its dashboard also shows pending bytes and operations. Customize `s3_replication_runbook_url` for your fork and, in recovery, tune `s3_replication_latency_threshold_seconds`. See the [S3 replication alert runbook](../docs/runbooks/s3-replication-alerts.md). Missing S3 metric data is shown as insufficient data, not a healthy reading, and does not send an ALARM notification; operators must review it. These alarms add charges and cannot prove that all objects are protected.

Set `db_secret_replica_region` in the primary environment to the recovery region to replicate the primary connection secret there. This incurs additional Secrets Manager charges. The replicated secret contains the primary endpoint and must be combined with the recovery connection secret's endpoint; see [platform/README.md](../platform/README.md). Protect Terraform state as sensitive: it contains the database password.

Set `enable_db_backup_replication = true` in the recovery environment to replicate primary RDS automated backups using a dedicated recovery-region KMS key. Set `db_replicated_backup_retention_days` to an account-supported value. Data transfer, backup storage, and the KMS key add charges. Enabling replication does not prove a restore works: wait for a usable recovery window and test a restore. Protect the key for as long as the backups are needed; losing it makes encrypted backups unusable.

For automated image releases, set `enable_github_actions_identity`, `github_repository`, and `github_branch` in the primary environment. The OIDC provider is account-wide: set `manage_github_oidc_provider = true` only if no other stack owns it. After applying, configure the GitHub Actions repository variables described in [platform/gitops/README.md](../platform/gitops/README.md). Never commit account-specific role ARNs or credentials.

For regional alarm notifications, set `enable_alert_notifications = true` and supply `alert_notification_emails` in each environment's local `terraform.tfvars`, then plan and apply each environment. Confirm the SNS subscription email for **each** region; pending subscriptions do not receive notifications. The `alert_topic_arn` output identifies the destination for alarms named `<project_name>-<environment_role>-*` in the same region and account. This sets up notification delivery only: enabling notifications alone does not create alarms or dashboards. Test actual alarm actions and confirm email delivery before relying on alerts. SNS, its customer-managed KMS keys and CloudWatch alarms incur charges. Keep email addresses and Terraform state private.

To monitor the recovery read replica, enable `enable_replica_observability` in the recovery environment after enabling regional notifications. It creates two CloudWatch alarms: sustained lag above the configurable threshold (or missing data), and a negative/unavailable lag value. Customize `replica_alert_runbook_url` for your fork and tune `replica_lag_threshold_seconds` to your operational needs. See the [replica alert runbook](../docs/runbooks/replica-alerts.md). These alarms do not validate recovery readiness or guarantee RPO, and incur CloudWatch alarm charges.

After deploying the application ingress, identify its ALB and target group in each region and set `service_load_balancer_name`, `service_target_group_name`, and `enable_service_observability = true` in each local tfvars file. Terraform verifies that the target group is attached to the selected ALB. This adds a service dashboard and alarms for missing/zero healthy targets, five-minute server errors and sustained p95 response latency. Use `service_error_threshold` and `service_latency_threshold_seconds` to tune the defaults of five 5xx responses and two seconds. Configure `service_alert_runbook_url` for your fork and see the [service alert runbook](../docs/runbooks/service-alerts.md). ALB health checks liveness; Kubernetes readiness separately checks the database. Idle traffic can produce no error or latency datapoints, and these checks cannot prove full DR readiness. Recreated ingress resources can change names; update the configuration accordingly. The additional alarms and dashboards incur charges.

Service observability also compares the managed node group's Auto Scaling in-service and desired instance counts. Enable one-minute `GroupDesiredCapacity` and `GroupInServiceInstances` metrics on that node group's Auto Scaling group if they are not already enabled; the alarm treats missing data as a problem. Review and re-enable metrics if the node group is replaced. An in-service EC2 instance is not necessarily a Kubernetes Ready node, so this alarm does not replace Kubernetes deployment and node-readiness monitoring. Node launches and updates can briefly create a capacity shortfall; the alarm waits five one-minute periods.

For Kubernetes readiness, enable `enable_cluster_readiness` in each region after enabling notifications. The role trusts only the configured service account and can publish only to the permitted metric namespaces; set `cluster_readiness_namespace` and `cluster_readiness_service_account` to match the Helm release. Once the image containing the verifier is built and promoted, set the chart's `clusterReadiness.enabled`, `clusterName`, `awsRegion`, and `roleArn` values using each region's Terraform outputs. The scheduled job checks every node's Ready condition and the selected deployment's desired, ready, available and updated replicas; errors stop publication. Two regional alarms treat unhealthy or missing data as breaching. Confirm actual metric publication and alarm recovery, and see the [runbook](../docs/runbooks/cluster-readiness-alerts.md). This adds CloudWatch custom metrics, alarm and job costs, and does not prove data integrity or writable recovery.

For external database-backed application readiness checks, enable `enable_readiness_observability` on primary and set `readiness_endpoints` to a map of environment names and service hostnames. The endpoints must allow Route 53 health checkers to reach HTTP port 80 and return a successful response at `/readyz`. Route 53 health-check metrics are available only in `us-east-1`, so this optional module requires the primary environment and its alert topic to be in that region. It creates health checks, alarms and a readiness dashboard; customize `readiness_runbook_url` for your fork. An outage of `us-east-1` can prevent these alarms and notifications, so use independent recovery-region checks during a regional incident. Recheck hostnames after ingress replacement. See the [readiness alert runbook](../docs/runbooks/readiness-alerts.md). Health checks and alarms add charges; a successful response does not prove that every pod or recovery dependency is healthy.

For ongoing recovery ECR checks, configure the GitHub Actions identity and repository variables as described in [platform/gitops/README.md](../platform/gitops/README.md), enable `enable_image_readiness_metrics` on primary, and enable `enable_image_readiness_observability` on recovery. The scheduled GitHub workflow verifies the promoted digest in recovery ECR and publishes a repository-specific custom metric every 15 minutes. A recovery alarm detects unavailable images or missing verifier heartbeats; a GitHub outage or schedule delay can also trigger it. The publisher identity is permitted to publish only to the designated metrics namespace and recovery region. Customize `image_readiness_runbook_url` for your fork; see the [image alert runbook](../docs/runbooks/image-readiness-alerts.md). The check is not a full image pull or deployment test and adds CloudWatch custom metric and alarm charges.

Alternatively, after enabling Kubernetes and image monitoring in recovery, enable `enable_in_cluster_image_readiness` and configure the recovery chart's `clusterReadiness.imageCheck.enabled` and `repositoryName`. The recovery service account can then describe only that ECR repository and publishes a separate `Verifier=Kubernetes` metric every minute. The image alarm and overview switch to this series; the GitHub workflow remains an independent, optional check and cannot mask a missing cluster heartbeat. Apply the IAM change before enabling the chart, and expect missing-data alerts until jobs publish. Check the [image alert runbook](../docs/runbooks/image-readiness-alerts.md) and validate the new metric and alarm before relying on them.

After enabling the service, database, S3, image and primary readiness monitoring above, set `enable_recovery_dashboard = true` in recovery. The recovery overview combines their metrics across regions; inspect the individual alarms and runbooks for investigation. It reads health-check IDs from primary Terraform state when applied, so the existing primary-state dependency remains. Missing or stale data is not proof of readiness, and the dashboard does not verify all Kubernetes nodes and pods or writable recovery.

Every `*.tfvars`, `backend.hcl`, and `.terraform/` directory is gitignored — only the `.example` templates are committed, so this project stays generic and safe to fork into any AWS account.

## Validating without applying anything

Safe to run at any time, with no AWS credentials or cost:

```powershell
terraform fmt -recursive -check
cd infrastructure/environments/primary   # or recovery, or bootstrap/state-backend
terraform init -backend=false
terraform validate
```

Security scanning (also safe, no credentials required):

```powershell
trivy config infrastructure/
```

## Design notes

- Both environments use the same reusable modules, parameterized by region, CIDR, and environment name — see [docs/decisions/0004-terraform-state-management.md](../docs/decisions/0004-terraform-state-management.md) for the state design rationale.
- Each environment keeps **separate Terraform state** (distinct S3 object keys), so a problem with one environment cannot block operations on the other. The recovery environment reads the primary's state as a read-only input (via `terraform_remote_state`) specifically to obtain the RDS instance ARN needed to create a cross-region read replica — see [docs/decisions/0002-database-recovery-method.md](../docs/decisions/0002-database-recovery-method.md).
- A single NAT gateway per environment is used by default to control cost; see [modules/networking/README.md](modules/networking/README.md) for the trade-off and how to change it.
- ECR replication is a registry-level (account + region) setting and is declared once, in the primary environment, rather than duplicated.
- The AWS Budget alert is similarly account-wide and declared once, in the primary environment.
- No account ID, bucket name, or other account-specific value is committed anywhere in this directory.

## Accepted security scan findings

A `trivy config` scan of this directory is clean at HIGH/CRITICAL severity. Two findings are knowingly accepted rather than fixed, both documented here and in the relevant module README:

- **AWS-0089 (LOW) — Terraform state S3 bucket does not have access logging enabled.** Enabling it would require a second, dedicated logging-destination bucket, adding cost and complexity disproportionate to the risk for this bucket (which only ever holds Terraform state objects, is already private, versioned, and encrypted with a customer-managed KMS key). Revisit if this project's state bucket ever holds more sensitive content.
- **AWS-0177 (MEDIUM) — RDS instances do not have deletion protection enabled.** Deliberately disabled by default (`deletion_protection = false` in [modules/rds-postgres](modules/rds-postgres/README.md)) so this project's teardown/cleanup instructions work without an extra manual step, appropriate for a portfolio/demo project with disposable test data. A final snapshot is still taken by default on destroy (`skip_final_snapshot = false`) as a safety net. Enable deletion protection for anything beyond a demo/portfolio exercise.
