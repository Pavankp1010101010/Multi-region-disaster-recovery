# S3 replication alerts

The source-region alarm detects failed replication operations. The
destination-region alarm detects sustained replication latency. S3 publishes
these metrics on a best-effort basis, and missing data is **not** evidence of
success. Metrics do not establish an RPO or guarantee that older objects were
replicated.

1. Check the source bucket's replication rule, the destination bucket, and
   the alarm's source bucket, destination bucket and rule dimensions. Confirm
   replication metrics are enabled and inspect both regional dashboards.
2. For failures, inspect S3 replication failure events if configured and
   check representative object version replication statuses. Examine the
   replication IAM role, bucket policies, encryption keys and permissions.
3. For latency, inspect pending operations and bytes alongside latency. A
   missing metric or absent destination bucket requires investigation even if
   no ALARM email arrived. Confirm the destination region and KMS key are
   available.
4. Correct the cause using the appropriate AWS recovery procedure and verify
   affected object versions. Existing failed objects may need S3 Batch
   Replication; do not assume that changing a rule automatically backfills
   them. Record the latest verified recovery data point and escalate if
   replication cannot be restored.
