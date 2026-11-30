# Stage 7 observability verification

The following checks were performed in a two-region demonstration deployment.
They show what was tested, not a guarantee of current health or of recovery
during an actual regional outage.

| Area | Evidence |
|---|---|
| Notifications | Both regional email subscriptions were confirmed; temporary test alarms delivered notifications. |
| Service | Regional application endpoints returned healthy responses. A temporary health check against a nonexistent path produced a real failing health-check metric and alarm, without changing the application. |
| Kubernetes | Scheduled jobs published node and deployment readiness values in both regions. All four corresponding alarms recovered to OK after initial missing-data alarms. Automated tests cover unready nodes, incomplete rollouts, and verifier errors. |
| Database | Recovery replica lag and unavailable-lag alarms were deployed and evaluated against live metrics. They do not prove data integrity or establish RPO. |
| S3 | A test object and its delete marker replicated to recovery. Destination metrics and the latency alarm were observed. The source failure alarm reported insufficient data; an actual S3 replication failure was not induced. |
| Image | Recovery jobs repeatedly verified the promoted digest in recovery ECR and published the dedicated Kubernetes-verifier metric. A separate temporary job used a deliberately unauthorized repository name: the ECR lookup failed, a zero metric was emitted, and a temporary alarm with actions disabled entered ALARM. The temporary job and alarm were removed. |
| Dashboard | The combined recovery overview was deployed, with regional service, readiness, database, S3, and image metrics. |

Terraform module tests, chart rendering, application tests and the image release
and infrastructure CI workflows passed for the changes. The image check
inspects ECR metadata, not a full pull; Kubernetes readiness does not prove
write recovery. S3 metrics are best effort and missing data is not health.
The optional GitHub image-check schedule did not produce a scheduled run
during the observation window; the verified recovery-cluster check uses a
separate metric so that GitHub cannot mask its missing heartbeat.

The controlled failover and failback exercises, full data reconciliation,
measured RTO/RPO, and production-scale tests remain outstanding.
