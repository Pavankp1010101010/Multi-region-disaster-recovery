# 0001 — Warm Standby Recovery Model

## Status
Accepted

## Context

Disaster recovery designs typically fall on a spectrum: backup/restore (cold), pilot light, warm standby, or fully active-active (hot). Each trades cost against recovery speed.

## Decision

Use a **warm standby** model: the recovery region keeps its network, EKS cluster, and application deployment configuration running and ready at all times, but at **reduced capacity** (fewer nodes/replicas, smaller instance sizes) compared to the primary region. Capacity is scaled up as part of the failover runbook when a disaster is declared.

## Consequences

- **Faster recovery than cold/pilot-light:** the cluster and application are already deployed and passing health checks before a disaster is declared, so recovery time is dominated by data promotion/restore and traffic switching, not infrastructure bring-up.
- **Lower cost than active-active:** the recovery region does not need to run at full production capacity continuously.
- **Still requires a scale-up step:** the runbook must include scaling recovery-region workloads up to serving capacity as part of failover, and this scale-up time counts toward the measured RTO.
- **Ongoing cost:** unlike a pure backup/restore or pilot-light approach, the recovery region has a non-trivial standing cost (running EKS nodes, a live replica, etc.). This is an explicit, accepted trade-off for a better RTO, and should be weighed against actual measured costs before adopting this pattern for a non-portfolio/production use case.
