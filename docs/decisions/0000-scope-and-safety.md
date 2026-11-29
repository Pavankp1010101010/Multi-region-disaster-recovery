# 0000 — Scope and Safety (Stage 0)

## Status
Accepted

## Region pair (0.1)

- **Primary region:** `us-east-1`
- **Recovery region:** `us-west-2`

Rationale: both are large, mature, standard AWS commercial regions with full support for EKS, RDS cross-region read replicas, S3 cross-region replication, ECR replication, and Route 53 — no regional service-availability gaps to work around. They are geographically separated (opposite coasts) so a regional event affecting one is very unlikely to affect the other, while latency between them is still low enough for practical replication and testing. Readers adapting this project can substitute any two regions that support the same services.

## Disaster scenario and "service restored" definition (0.2)

**Simulated scenario:** the primary region's application tier becomes unavailable or unreachable (for example, the primary EKS cluster/ALB stops serving traffic, or the region is treated as unavailable for the purposes of the exercise). This project does not simulate an actual AWS regional outage (not possible to trigger safely); it simulates the operational response as if one occurred, by deliberately freezing/removing primary traffic/capacity during a controlled test window.

**"Service restored" means, concretely:**
1. The recovery region's health/readiness endpoint returns a healthy response when called from outside the recovery region (i.e., real external verification, not just an in-cluster check).
2. The application can perform its database-backed operation successfully against the promoted/restored database.
3. Public traffic (via DNS) is being routed to the recovery region.

## Recovery objectives and measurement method (0.3)

- **RTO target:** ≤ 60 minutes — measured as elapsed wall-clock time from the moment the disaster is declared (runbook step 1 timestamp) to the first successful external verification of the recovered service (runbook step "verify service from outside the recovery region").
- **RPO target:** ≤ 15 minutes — measured as the difference between the timestamp of the last committed transaction visible in the primary database before the disaster and the timestamp of the last transaction present in the promoted recovery database (replica lag at promotion time, or last backup timestamp if restoring from backup instead).
- These are provisional targets. Actual results will be measured during Stage 8/9 exercises and reported honestly, including if targets are missed.

## In-scope and out-of-scope (0.4)

**In scope:**
- Application compute (Kubernetes workloads in both regions)
- Application configuration and secrets availability in the recovery region (mechanism only — no secret values committed to source control)
- Database (primary + cross-region replica, plus independent backups as a second recovery path)
- Container images (built once, available in both regions)
- DNS/traffic failover (health-check-based failover routing)
- Infrastructure-as-code and its state (with a documented recovery approach for the state itself)
- Observability of primary health and recovery readiness

**Out of scope (for this iteration):**
- Compliance/regulatory certification work
- Multi-AZ tuning beyond what EKS/RDS provide by default (this project addresses regional failure, not AZ-level HA, which is a separate concern)
- Non-AWS external dependencies/third-party SaaS integrations
- Cost optimization beyond basic right-sizing of the warm-standby recovery footprint
- Automated, unattended failback (failback is always a deliberate, manual, documented action — see [0005](0005-manual-failback.md))

## Dedicated test account/environment and cost controls (0.5)

- All cloud resources for this project are created in a dedicated AWS account/environment kept separate from unrelated workloads, so that DR testing, failover drills, and teardown cannot affect anything else.
- An AWS Budget alert is configured to notify on spend thresholds. A budget alert is a notification, not a hard spending cap — it does not by itself stop resource creation or charges.
- Resources are tagged consistently (for example, a project tag) to support an explicit inventory and cleanup checklist (tracked in `docs/validation/` and the cost/cleanup guide once Stage 10 is reached).
- No destructive or failover procedure is run outside of an isolated exercise window.
- Terraform plans are reviewed, and the target account/region is confirmed, before every `apply` or `destroy`.

## Checkpoint

This document identifies the region pair, disaster scenario, recovery targets and how they're measured, in-scope/out-of-scope items, and cost/safety controls for a dedicated test environment. No cloud resources are provisioned before this checkpoint.
