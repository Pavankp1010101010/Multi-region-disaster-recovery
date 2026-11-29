# 0002 — Database Recovery Method

## Status
Accepted

## Context

The database is the hardest part of regional recovery: it is the one component that cannot simply be redeployed from an image, because it holds state. Options considered: (a) cross-region read replica promoted on failover, (b) independent backup/restore only, (c) both.

## Decision

Use **both**, layered:

1. **Primary mechanism — RDS cross-region read replica:** an asynchronous read replica of the primary PostgreSQL database is maintained in the recovery region. On a declared disaster, the replica is promoted to a standalone writable primary. This is the fast path and drives the measured RPO (bounded by replication lag at the moment of promotion).
2. **Secondary, independent mechanism — backups:** automated backups/snapshots are also taken and tested with an independent restore exercise (Stage 9.1), decoupled from the replica. This protects against scenarios where replication itself is unhealthy, lagging badly, or was affected by the same event as the primary (for example, a bad write that was already replicated).

## Consequences

- **Lower RPO in the common case:** replica promotion is typically much faster and loses much less data than restoring from a periodic backup.
- **A true second line of defense:** if the replica is unusable at the time of the disaster, backups provide an independent recovery path, at the cost of a worse RPO/RTO for that path, which is explicitly measured and documented rather than assumed.
- **More to build and test:** both paths must be implemented, documented, and exercised (Stage 5.1/5.2 and Stage 9.1), which is more work than choosing one mechanism, but it matches the project's goal of demonstrating a realistic, defensible recovery strategy rather than a single point of failure.
- **Replica lag must be observable:** Stage 7.3 requires tracking replication lag so that, at disaster time, the operator can make an informed promote-vs-restore decision instead of guessing.
