# Multi-Region Disaster Recovery

A portfolio project to design, implement, and test recovery of a cloud application and its infrastructure in a second AWS region after a regional disaster.

This project is intentionally distinct from the existing `aws-gitops-platform` project:

- The existing project demonstrates application delivery, GitOps, monitoring, and database backup/restore on a single EC2 host running K3s.
- This project will focus on regional disaster recovery: recovery-region readiness, cross-region data and artifact protection, infrastructure recovery, traffic failover, and measured recovery objectives.
- The projects may share ideas, but this repository should not simply duplicate the existing platform.

## Status

Stage 0 (scope and safety), Stage 1 (design decisions and architecture), Stage 2 (demo application), Stage 3 (Terraform foundations), Stage 4 (EKS clusters, GitOps application deployment), and Stage 5 (RDS cross-region replication, independent backups, ECR replication, S3 object storage replication) are complete and verified live. The application runs against a real, replicated PostgreSQL database and S3 object storage in both regions — including a genuine application-level file upload/list/download workflow authenticated purely via IRSA — with cross-region database, image, and object replication all demonstrated working end-to-end, and an independent backup restore tested successfully. Stage 6 (CI/CD security: OIDC-based deployment, automated scanning) is next.

## Start here

1. Read [PROJECT_PLAN.md](./PROJECT_PLAN.md) for the full objective, staged checkpoints, and safety guidance.
2. Read [docs/architecture/README.md](docs/architecture/README.md) for the architecture and failover flow diagrams.
3. Read [docs/decisions/](docs/decisions/README.md) for the scope/safety definition and the design decisions behind this project (warm standby, database recovery method, DNS failover, Terraform state, manual failback) and [docs/decisions/LIMITATIONS.md](docs/decisions/LIMITATIONS.md) for known trade-offs.
4. Run the [demo application](application/README.md) locally and its tests.
5. See [infrastructure/](infrastructure/README.md) for the Terraform networking/IAM/state-backend foundations.
6. See [platform/](platform/README.md) for the EKS Kubernetes/Helm/Argo CD GitOps deployment.
7. Use the README and plan as the handoff context when continuing in a new session.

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

