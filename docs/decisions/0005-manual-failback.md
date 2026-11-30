# 0005 — Manual, Deliberate Failback

## Status
Accepted

## Context

After a failover, the primary region eventually becomes healthy again. It is tempting to automatically switch traffic/data back once health checks pass, but this is dangerous: the recovery region's database has likely diverged from the (now-stale) primary, so an automatic switch back risks silent data loss or conflicting writes.

## Decision

Failback is **always a separate, deliberate, manually-initiated procedure**, never an automatic reaction to the primary region's health checks passing again. Failback requires:

1. Confirming the primary region is genuinely healthy and ready (infrastructure, not just a health check blip).
2. A **data reconciliation/synchronization step** to bring the primary region's database up to date with any writes that occurred in the recovery region while it was serving traffic (direction of replication is reversed or data is re-synced, depending on the chosen database recovery method).
3. Re-verifying application health and data integrity in the primary region before traffic is moved back.
4. A controlled, documented traffic switch back (mirroring the failover runbook, with the roles of primary/recovery reversed for the purposes of the switch), with external verification afterward.

## Consequences

- **Reduces the risk of data divergence/loss** that an automatic failback could cause; it does not guarantee safety without correct fencing and reconciliation.
- **Failback is slower and more manual than failover**, by design — this asymmetry is intentional and documented, not an oversight.
- **Requires its own tested runbook and exercise** (Stage 9.3), separate from the failover runbook, including how reconciliation is actually performed for this project's chosen database recovery method.
- **Operationally, this means a disaster response has two phases with a human decision point in between** — "stabilize in recovery region" and, only later and separately, "return to primary region" — rather than a single automated round trip.

The optional [isolated failback restore](../../infrastructure/environments/failback/README.md)
prepares a new database from a copied recovery snapshot without overwriting
the original primary. Its complete restore, data reconciliation and traffic
switch procedure has not been demonstrated. S3 writes and deletes need their
own reconciliation; the stack does not perform it.
