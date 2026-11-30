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

- Cross-region read replica promotion assumes the replica itself was healthy and not significantly lagging at disaster time; this project treats "replica too far behind or unavailable" as a real failure mode and falls back to backup restore in that case, with a correspondingly worse RPO, which is measured and reported honestly rather than hidden.
- **Automated backup retention is 1 day** in this build, not the originally planned 7 — some AWS accounts (e.g. those under a Free Tier restriction) reject a longer retention period on RDS outright. This only affects the independent backup-restore recovery path (its own achievable RPO is correspondingly narrower); the primary cross-region replica path is unaffected and remains the main recovery mechanism. Readers deploying into an unrestricted account can safely increase this.
- Object storage (S3) replication, if in scope for a given build, is only as good as what the application actually writes to S3 and how recently. Any data generated and not yet replicated at disaster time is a genuine gap, not something this design eliminates.
- Secrets/configuration recovery in the recovery region depends on whatever external secret store or mechanism is documented for a given build; this repository does not include a secrets management backend by itself.

## Cost and infrastructure

- A warm standby in two regions, with EKS, RDS, cross-region replication, and data transfer, is not free, even at reduced capacity. This project documents actual observed costs rather than only estimates once real exercises have run.
- This project does not implement a hard automated spending cap. Budget alerts are notifications; they do not stop resource creation or billing by themselves.

## What this project intentionally does not cover

- AZ-level high availability tuning (a separate concern from regional DR; see [0000-scope-and-safety.md](0000-scope-and-safety.md)).
- Compliance/regulatory certification.
- Non-AWS/external SaaS dependency recovery.
- Fully automated, unattended failback (see [0005-manual-failback.md](0005-manual-failback.md)).
