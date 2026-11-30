# Isolated database rehearsal

This optional, separately state-managed stack restores an encrypted PostgreSQL
snapshot into a new primary-region database, then creates a cross-region read
replica of that **isolated** source. It does not promote or modify the
project's existing recovery replica. The snapshot can contain sensitive data;
use only a dedicated test environment and restrict state, access, and
networking accordingly.

Two RDS instances, storage, backups, cross-region transfer and KMS use incur
charges. Application endpoints and their load balancers, if created for an
exercise, add further charges. The source and promoted recovery instance
retain automated backups for seven days by default. Some account plans limit
retention to one day; `backup_retention_days` can be reduced if required,
but that substantially shortens the recovery window. Retain the manual source
snapshot and review independent backups; a short-lived rehearsal is not a
production backup strategy. A budget notification is not a spending cap.

## Preparation

1. Select an available, encrypted **manual** PostgreSQL snapshot and verify
   that the exercise may use its contents. If starting with an automated
   backup, copy it to a uniquely named manual snapshot and wait for it to
   become available. Automated backups can expire during the exercise, which
   would make later Terraform plans fail. Keep the manual snapshot until the
   stack has been fully removed. Snapshot credentials are inherited; confirm
   the corresponding credentials are available without recording them in
   Terraform variables or Git.
2. Provide existing regional VPCs, database subnet groups and client security
   groups, plus a recovery-region KMS key. The stack creates dedicated DB
   security groups allowing PostgreSQL only from the specified client groups.
   Choose client groups restricted to rehearsal workloads where possible: a
   group shared by cluster nodes also permits other workloads on those nodes
   to reach the database port. Both databases are private. This stack does not
   create Kubernetes applications, ingress resources, or traffic routing.
3. Copy the example backend and variable files to ignored local files. Use a
   **unique** state object key, rehearsal name and final snapshot names for
   each exercise. Do not reuse the primary or recovery state keys.
4. Initialize using the local backend file, inspect a saved plan, and verify
   that it creates only the two intended rehearsal databases and their two
   database security groups:

   ```powershell
   terraform init '-backend-config=backend.hcl'
   terraform plan '-out=rehearsal.tfplan'
   terraform show rehearsal.tfplan
   terraform apply rehearsal.tfplan
   ```

Wait for both instances to become available and verify the recovery instance
really replicates the isolated source. The existing project replica must
remain attached to the original source. Database endpoints are Terraform
outputs; keep them and state files private.

## Promotion and cleanup

Promotion is irreversible. Do not set `promote_recovery = true` on a fresh
stack. First freeze **all** isolated source writes, record the final committed
data point, wait for the isolated replica to catch up, and verify backups and
the application test plan. After draining database clients, the optional
`fence_source_access = true` removes the source security group's client
ingress. Review and apply this separately, then verify the effective AWS rule.
Security-group changes alone do not terminate every established connection,
so they are not a substitute for stopping and draining writers. Set
`promote_recovery` only on the existing rehearsal stack, save a new plan, and
confirm the only intended DB change is an in-place promotion of its recovery
instance before applying. Verify actual RDS status, replication source and
application writes afterward; a Terraform plan alone is not proof. Never use
this procedure against an unrelated database.

Both instances default to deletion protection and require final snapshots.
After failback and evidence review, explicitly set `deletion_protection =
false`, review and apply that change, then review a destroy plan containing
only the rehearsal resources. Final snapshots remain billable after instance
deletion; inventory, retain or delete them according to the agreed data
retention plan. Remove temporary application resources separately, and verify
cleanup. Never destroy the existing primary or recovery stacks as part of this
exercise.

This stack prepares the database pair only. A complete endpoint rehearsal,
safe write fencing, data reconciliation and failback still require a separately
verified runbook and application test fixture.
