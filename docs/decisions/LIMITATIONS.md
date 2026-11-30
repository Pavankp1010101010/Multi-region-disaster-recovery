# Known Trade-offs and Limitations

This project is portfolio/demonstration-scale. Being explicit about its limitations is part of the evidence — claiming capabilities that haven't been tested would undermine the project's credibility.

## Scale and realism

- The demo application is deliberately small (one or a few database-backed operations). It is enough to prove the DR mechanics end-to-end, not a realistic production workload's data volume, write rate, or schema complexity.
- Recovery-region capacity is a warm standby at reduced scale. A real production failover at full traffic would need load testing of the scaled-up recovery capacity, which is out of scope here.

## Measurement honesty

- RTO/RPO figures reported anywhere in this project (`docs/validation/`) are **measured from actual exercises**, not assumed from the provisional targets in [0000-scope-and-safety.md](0000-scope-and-safety.md). If a test misses the target, that is reported as-is, along with the cause and any remediation.
- A single successful exercise is not proof of a repeatable capability; where practical, exercises are repeated after fixes (Stage 9.5) rather than only run once.

## DNS and traffic failover

- DNS failover is bounded by record TTLs and real-world resolver/client caching behavior, which this project cannot fully control or eliminate — only minimize and document (see [0003-dns-failover-approach.md](0003-dns-failover-approach.md)).
- Health-check-driven failover trades false-positive risk (failing over on a transient blip) against false-negative risk (not failing over fast enough); the chosen thresholds are a judgment call, not a guarantee.

## Data protection boundaries

- Cross-region read replica promotion assumes the replica itself was healthy and not significantly lagging at disaster time. An independent snapshot restore was tested in the primary region, but backup availability and restore in the recovery region have not been demonstrated; it is not yet a verified fallback during a primary-region outage.
- The live deployment used **one day of automated backup retention** after a longer period was rejected by the account. Retention determines how far back a recovery point may be available; it is not a measurement of RPO or replica lag. The module defaults to seven days, subject to account restrictions.
- Object storage (S3) replication, if in scope for a given build, is only as good as what the application actually writes to S3 and how recently. Any data generated and not yet replicated at disaster time is a genuine gap, not something this design eliminates.
- The recovery database connection secret does not contain the inherited database password. Initial setup retrieved it from the primary region and copied it into a recovery Kubernetes Secret. Rebuilding that Secret during a primary-region outage is therefore not currently demonstrated. A recovery-local credential mechanism is required and must be tested before treating this recovery path as independent.

## Cost and infrastructure

- A warm standby in two regions, with EKS, RDS, cross-region replication, and data transfer, is not free, even at reduced capacity. This project documents actual observed costs rather than only estimates once real exercises have run.
- This project does not implement a hard automated spending cap. Budget alerts are notifications; they do not stop resource creation or billing by themselves.

## What this project intentionally does not cover

- AZ-level high availability tuning (a separate concern from regional DR; see [0000-scope-and-safety.md](0000-scope-and-safety.md)).
- Compliance/regulatory certification.
- Non-AWS/external SaaS dependency recovery.
- Fully automated, unattended failback (see [0005-manual-failback.md](0005-manual-failback.md)).
