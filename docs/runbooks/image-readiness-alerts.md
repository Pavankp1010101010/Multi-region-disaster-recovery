# Recovery image readiness alerts

The configured verifier checks whether the promoted immutable digest exists in
recovery ECR and publishes a CloudWatch metric. The alarm also breaches on
missing heartbeats. The recovery Kubernetes job publishes the
`Verifier=Kubernetes` series every minute; the optional GitHub workflow
publishes a separate repository-only series every 15 minutes. Inspect the
dimensions and period of the configured alarm to identify the active source.

1. Inspect the alarm metric and the active verifier: the recovery readiness
   CronJob and its latest job logs, or the GitHub Actions workflow runs.
   Missing data may mean a scheduling, API, credentials, ECR, or CloudWatch
   failure, rather than a missing image.
2. Compare the digest in the shared Helm values with the recovery repository
   using `aws ecr describe-images`. Do not replace it with a mutable tag.
3. If missing, restore the verified image through an approved publication or
   replication process and check the exact recovery digest. Correct any
   verifier permission or connectivity issue and confirm new metric values
   and alarm recovery.
4. If the verifier or its identity service is unavailable, perform independent
   recovery-region checks and escalate. A missing heartbeat is not proof that
   the image itself is absent.

The check verifies ECR metadata, not that every layer can be pulled or that
the application starts. GitHub schedules can be delayed. The cluster verifier
depends on the recovery Kubernetes API, job scheduling, IRSA and ECR access.
Both approaches incur CloudWatch custom-metric and alarm charges.
