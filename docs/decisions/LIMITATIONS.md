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
- A future health-check-driven failover would trade false-positive risk
  against false-negative risk. The existing health checks are monitoring
  only and do not control traffic.
- The current exercise uses private Kubernetes port-forwards, not public
  endpoint switching, a stable DNS name or failover routing. Public recovery,
  DNS switching, client caching and automatic failback prevention remain
  unverified.

## Data protection boundaries

- Cross-region read replica promotion assumes the replica itself was healthy and not significantly lagging at disaster time. A replicated automated backup was restored independently in the recovery region, and test item IDs, names, and timestamps matched the replica in one comparison. This does not demonstrate a full recovery during a primary-region outage or prove all application data is protected.
- The live deployment used **one day of automated backup retention** after a longer period was rejected by the account. Retention determines how far back a recovery point may be available; it is not a measurement of RPO or replica lag. The module defaults to seven days, subject to account restrictions.
- Object storage (S3) replication, if in scope for a given build, is only as good as what the application actually writes to S3 and how recently. Any data generated and not yet replicated at disaster time is a genuine gap, not something this design eliminates.
- The optional S3 version inventory compares metadata only; it neither reconciles recovery writes nor proves byte-for-byte equality or version-history equivalence. Safe failback for object data remains a separately reviewed, unverified operation.
- Optional S3 replication metrics migrate the original all-object legacy rule to V2 with delete-marker replication enabled. Lifecycle-generated delete markers are not replicated by this V2 rule; permanent deletion of a particular version is not replicated either. The metrics are best-effort, incur custom-metric charges, and do not enable S3 Replication Time Control or guarantee an RPO.
- The recovery database connection secret does not contain the inherited database password. The primary connection secret can be replicated into the recovery region; its password was used successfully to connect to the recovery database and create a disposable Kubernetes Secret using recovery-region secret reads. A full primary-region outage and recovery of the complete application have not been exercised. Secret replication lag, recovery-region KMS access, IAM permissions, and Kubernetes Secret access remain dependencies.
- Recovery Terraform reads primary environment state to configure the database replica and backup replication. If that state or its backend is unavailable during a primary-region outage, a fresh recovery apply may be blocked; recovery of the state backend and a primary-independent apply have not been demonstrated.
- Optional external `/readyz` checks use Route 53 health-check metrics and alarms in `us-east-1`, with notifications in that region. They cannot be relied on during a regional outage affecting that monitoring path and do not verify all pods or recovery dependencies.
- Optional recovery image monitoring can use either scheduled GitHub Actions or a recovery-cluster job, with ECR and CloudWatch dependencies. Missing metrics trigger an alarm but may indicate a verifier or monitoring-path outage rather than an unavailable image. A successful metadata lookup does not prove image layers can be pulled or that a deployment starts.
- Kubernetes readiness monitoring requires an in-cluster scheduled verifier and CloudWatch access. Missing telemetry alarms but does not identify whether the workload or the monitoring path failed. Node readiness and the selected deployment's replica status do not prove data integrity or writable recovery.

## Cost and infrastructure

- A warm standby in two regions, with EKS, RDS, cross-region replication, and data transfer, is not free, even at reduced capacity. This project documents actual observed costs rather than only estimates once real exercises have run.
- This project does not implement a hard automated spending cap. Budget alerts are notifications; they do not stop resource creation or billing by themselves.
- The release workflow gates automatic image promotion on tests, scanning, and cross-region image availability. Direct changes to GitOps configuration or privileged branch pushes can bypass this workflow unless appropriate GitHub branch protections are configured.
- The default Kubernetes version is not a permanent support guarantee. Check the [EKS version lifecycle](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html) before deploying, budget for extended support where applicable, and plan tested upgrades; AWS can automatically upgrade clusters after extended support ends.

## What this project intentionally does not cover

- AZ-level high availability tuning (a separate concern from regional DR; see [0000-scope-and-safety.md](0000-scope-and-safety.md)).
- Compliance/regulatory certification.
- Non-AWS/external SaaS dependency recovery.
- Fully automated, unattended failback (see [0005-manual-failback.md](0005-manual-failback.md)).
