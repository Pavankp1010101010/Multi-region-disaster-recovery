# 0003 — DNS/Traffic Failover Approach

## Status
Accepted

## Context

Once the recovery region is verified healthy, traffic must be redirected from the primary region to the recovery region. Options considered: fully automated Route 53 health-check failover, a manual/operator-triggered DNS change, or a simulated-only approach without a real public domain.

## Decision

Use **Amazon Route 53 health checks with failover routing policy**, backed by a domain the operator controls:

- A Route 53 health check continuously monitors the primary region's application endpoint.
- A failover routing policy (primary/secondary records) is configured so that when the primary health check fails, DNS answers automatically shift to the recovery region's endpoint.
- The actual disaster **declaration** in this project remains a deliberate, documented, operator-driven decision (per the runbook) — automation handles the DNS mechanics once the decision/verification steps are complete, not the decision itself.

Anyone adapting this project needs to supply their own domain and hosted zone; this is treated as reader-specific configuration, not something this repository hardcodes.

## Consequences

- **Demonstrates a realistic, production-pattern failover mechanism** rather than only a documented manual DNS edit, which is stronger portfolio evidence.
- **DNS caching/TTL effects must be documented and accounted for:** even with automated failover, resolvers and clients may cache the previous answer for up to the record's TTL, which affects real-world and measured RTO. Low TTLs are used and the effect is called out explicitly in the runbook and validation evidence.
- **Requires a real, operator-owned domain and public hosted zone**, which is an extra prerequisite compared to a fully simulated approach. This project treats the domain as external, reader-supplied configuration — no domain name, registrar, or hosted zone identifier is stored in this repository.
- **Health check false positives/negatives are a risk:** the health check endpoint and failure threshold must be chosen carefully so that transient primary blips do not trigger unwanted failover, and genuine failures are detected promptly. This trade-off is documented in the runbook and limitations.
