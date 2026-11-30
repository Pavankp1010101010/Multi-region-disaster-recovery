# Recovery image readiness alerts

The scheduled GitHub Actions verifier checks whether the promoted Helm image
digest is present in the recovery ECR repository and publishes a CloudWatch
metric there. An unavailable image or a missing verifier heartbeat triggers
the alarm after the configured evaluation period.

1. Inspect the recovery image readiness metric and the latest **Recovery image
   readiness** workflow runs. The alarm may reflect a failed image lookup,
   missing credentials, a disabled or delayed schedule, a GitHub outage, or a
   CloudWatch publishing failure.
2. Compare the digest in the shared Helm values with the image in the recovery
   repository using `aws ecr describe-images`. Do not deploy a mutable tag in
   place of the verified digest. Check the latest image release and replication
   status in the primary region when it is available.
3. If the image is missing, restore the verified image through an approved
   publication or replication process, then verify the exact digest in the
   recovery registry. Re-run the workflow and check that its metric and alarm
   recover.
4. If GitHub or the identity service is unavailable, perform independent
   recovery-region checks and escalate. A missing heartbeat is not proof that
   the image itself is absent.

The check verifies registry metadata, not that every image layer can be pulled
or that the application starts. GitHub schedules can be delayed; tune the
alarm for your operating environment. The OIDC trust and CloudWatch alarm are
dependencies, and the metric incurs custom-metric charges.
