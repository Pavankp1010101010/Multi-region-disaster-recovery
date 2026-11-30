# Isolated failback restore

This optional, separately state-managed stack restores a **new** private
PostgreSQL database from a manual snapshot copied from the recovery region.
It does not overwrite the old primary, move traffic, reconcile S3 objects,
or recreate cross-region replication. It is intended for a controlled,
manually approved exercise; the complete procedure has not yet been tested.
Do not treat it as an automated production failback.

The database, snapshots, backups, KMS operations and cross-region transfer
incur charges. Snapshot contents and credentials are inherited and may be
sensitive. Seven days of automated backups are configured by default;
accounts that prohibit that retention can explicitly select a shorter period,
with a correspondingly smaller recovery window.

## Prepare a recovery snapshot

1. Establish which database and bucket are authoritative. Stop all recovery
   writers, drain existing sessions, fence client access, record the last
   committed data point and keep the old primary fenced. Do not proceed if
   competing writers or unresolved data conflicts exist.
2. Take a uniquely named **manual** snapshot of the promoted recovery DB,
   wait until it is available, and copy it to the target region using a KMS key
   in that region. The caller needs RDS and KMS permissions in both regions.
   The following shows the AWS CLI operations; replace every placeholder:

   ```powershell
   aws rds create-db-snapshot --region <recovery-region> `
     --db-instance-identifier <promoted-recovery-db-id> `
     --db-snapshot-identifier <unique-recovery-snapshot-id>
   aws rds wait db-snapshot-available --region <recovery-region> `
     --db-snapshot-identifier <unique-recovery-snapshot-id>
   aws rds copy-db-snapshot --region <target-region> `
     --source-region <recovery-region> `
     --source-db-snapshot-identifier <recovery-snapshot-arn> `
     --target-db-snapshot-identifier <unique-target-snapshot-id> `
     --kms-key-id <target-region-kms-key-arn>
   aws rds wait db-snapshot-available --region <target-region> `
     --db-snapshot-identifier <unique-target-snapshot-id>
   ```

3. Inspect both snapshots: source instance, creation time, availability,
   encryption, engine and copied-from ARN. Confirm the snapshot was taken
   **after** the final recovery write was committed and writers were fenced.
   A lineage check cannot prove the snapshot contains that final write.

## Restore and cut over

Copy the example backend and variable files to ignored local files, using a
new state key and unique database/final-snapshot names. Supply the copied
snapshot ID and the original recovery snapshot ARN. Initialize, save and
inspect a plan: only the new database and its dedicated security group should
be created. Client ingress is disabled by default; enable it only in a
separately reviewed change for an appropriately restricted client group.
Shared EKS node security groups can allow other workloads on those nodes to
reach the port.

```powershell
terraform init '-backend-config=backend.hcl'
terraform plan '-out=failback.tfplan'
terraform show failback.tfplan
terraform apply failback.tfplan
```

Point a separately isolated application at the new DB using a securely
created Kubernetes Secret and the inherited snapshot credentials. Confirm
the final recovery marker, application records and write behavior before
switching test traffic. Keep the old source and recovery writers fenced so
there is only one writer. A private port-forward exercise does not prove
public routing or DNS failover.

This restores database state as of the snapshot; it does not reconcile S3.
Recovery-region object writes, deletes, object versions and delete markers
need a separately reviewed reconciliation and verification plan before
application traffic returns. `aws s3 sync` alone does not preserve version
history or prove deletion equivalence. If that plan has not been completed,
do not claim a complete application failback.

For a bounded, **read-only** starting inventory, the application package
provides an S3 version comparison script. After installing its existing
dependencies, run it from `application/` with the recovery bucket as source,
the intended primary-side bucket as destination, and a non-empty exercise
prefix:

```powershell
$inventory = node .\scripts\compare-s3-versions.js `
  --source-bucket <recovery-bucket> --source-region <recovery-region> `
  --destination-bucket <primary-bucket> --destination-region <primary-region> `
  --prefix <exercise-prefix>
if ($LASTEXITCODE -ne 0) { throw "S3 inventory failed; do not reconcile." }
$inventory | Set-Content -Encoding utf8 <private-ignored-output-path>
```

The script requires versioning enabled on both buckets and permission to read
bucket versioning and list object versions. It includes versions and delete
markers under the prefix and refuses inventories exceeding 10,000 entries
per bucket. Outputs contain bucket names, keys and version IDs: keep them
private and never commit them. Freeze object writers throughout inventory and
reconciliation; a listing is not an atomic snapshot. Matching ETag and size
are only metadata, not content-integrity or history proof. The script does
not copy, delete or resolve conflicts; review and perform those actions
separately. This helper has not yet been executed against live buckets.

## Cleanup

Keep both source and copied snapshots until the restored data and evidence
have been reviewed. To remove the new DB, first explicitly disable deletion
protection in a reviewed apply, then inspect the destroy plan. A final DB
snapshot is mandatory and remains billable after destruction. Inventory the
manual source, copied and final snapshots and remove only specifically
approved resources; keep or delete them according to the agreed retention
policy. Do not destroy the original primary or recovery environments.
