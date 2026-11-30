# Recovery database replica alerts

These alarms monitor the recovery RDS instance's `ReplicaLag` metric. They are
an early warning, not proof that the recovery region is ready or that the
project's recovery point objective will be met.

## Investigate

1. Check the alarm's region, instance identifier, metric graph, threshold, and
   recent history in CloudWatch. Missing metric data can trigger the lag alarm;
   the separate unavailable alarm detects a negative lag value.
2. In the recovery region, inspect the RDS instance status, replication status
   and recent RDS events. Check source database health and network or service
   disruptions as appropriate. Record the time and observed values.
3. If lag is high, determine the cause and restore replication if safe. If the
   value is negative or absent, treat the recovery point as unknown; do not
   assume a value of zero or promote solely on the alarm.
4. Confirm the metric and replication status recover. If they do not, escalate
   and assess recovery backups and their latest restorable time. Follow the
   approved disaster declaration and recovery procedure rather than promoting
   or restoring automatically.

An alarm threshold is not a measured RPO. A database replica may be caught up
while other recovery dependencies are unavailable, and a promoted replica
cannot automatically become a replica again.
