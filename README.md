# Multi-Region Disaster Recovery

A portfolio project to design, implement, and test recovery of a cloud application and its infrastructure in a second AWS region after a regional disaster.

This project is intentionally distinct from the existing `aws-gitops-platform` project:

- The existing project demonstrates application delivery, GitOps, monitoring, and database backup/restore on a single EC2 host running K3s.
- This project will focus on regional disaster recovery: recovery-region readiness, cross-region data and artifact protection, infrastructure recovery, traffic failover, and measured recovery objectives.
- The projects may share ideas, but this repository should not simply duplicate the existing platform.

## Status

The demonstration infrastructure was decommissioned on December 1, 2026 to
stop ongoing costs. The repository and historical evidence remain; a new
deployment requires provisioning infrastructure and a state backend again.

Before teardown, stages 0–5 were deployed and tested, including cross-region data replication and an independent recovery-region database restore whose test items matched the replica. Stage 6 demonstrated a CI-tested, scanned image release through repository-scoped OIDC, cross-region digest verification, and automatic GitOps rollout to both regions. **Accepted Stage 6 exception:** direct pushes remained enabled, so GitOps changes could bypass CI despite the plan's repository-wide security checkpoint. Stage 7 observability was deployed and verified as described in the [monitoring evidence](docs/validation/stage-7-observability.md), with documented gaps: the S3 failure alarm had insufficient data, and no real S3 replication failure was induced. A complete regional-outage exercise and measured RTO/RPO were not completed.

Stage 8 ended without a complete exercise. An isolated rehearsal replica was promoted after a controlled marker and source fence, but post-promotion application writes, recovery timing and failback were not verified before teardown. The private exercise could not demonstrate public endpoint routing or DNS failover. The failback and operator-helper implementations remain unverified.

## Start here

1. Read [PROJECT_PLAN.md](./PROJECT_PLAN.md) for the full objective, staged checkpoints, and safety guidance.
2. Read [docs/architecture/README.md](docs/architecture/README.md) for the architecture and failover flow diagrams.
3. Read [docs/decisions/](docs/decisions/README.md) for the scope/safety definition and the design decisions behind this project (warm standby, database recovery method, DNS failover, Terraform state, manual failback) and [docs/decisions/LIMITATIONS.md](docs/decisions/LIMITATIONS.md) for known trade-offs.
4. Run the [demo application](application/README.md) locally and its tests.
5. See [infrastructure/](infrastructure/README.md) for the Terraform networking/IAM/state-backend foundations.
6. See [platform/](platform/README.md) for the EKS Kubernetes/Helm/Argo CD GitOps deployment.
7. Review the unverified [isolated recovery rehearsal](docs/runbooks/isolated-recovery.md) and [failback restore](infrastructure/environments/failback/README.md) before planning an exercise.
8. Use the README and plan as the handoff context when continuing in a new session.

## Project outcome

The intended end state is a small, reproducible application platform that can be recovered in a second AWS region. The portfolio evidence should include:

- Infrastructure managed through Terraform.
- An application deployable in primary and recovery regions using Kubernetes, Helm, and GitOps.
- A documented strategy for database, object data, and container-image recovery.
- A controlled failover and planned failback procedure.
- Monitoring of service health and recovery readiness.
- A recovery exercise report with measured RTO and RPO, test evidence, limitations, and lessons learned.

## Important constraints

- The design is a warm standby: recovery infrastructure is ready at reduced capacity (see [docs/decisions/0001-warm-standby.md](docs/decisions/0001-warm-standby.md)).
- Multi-AZ high availability and cross-region disaster recovery address different failure scenarios; this project is specifically about regional recovery.
- Recovery objectives are targets until measured. Do not claim an RTO or RPO that has not been demonstrated.
- Backups must be restored in a test exercise to count as validated recovery capability.
- Failback should be deliberate and documented, not an automatic switch that risks data divergence.
- Keep cloud costs controlled. Use a dedicated test account/environment, budget alerts, and explicit cleanup instructions.
- Never commit credentials, secrets, Terraform state/plan files, or account-specific sensitive information.
