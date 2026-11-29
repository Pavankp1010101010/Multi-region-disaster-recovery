# Multi-Region Disaster Recovery

A portfolio project to design, implement, and test recovery of a cloud application and its infrastructure in a second AWS region after a regional disaster.

This project is intentionally distinct from the existing `aws-gitops-platform` project:

- The existing project demonstrates application delivery, GitOps, monitoring, and database backup/restore on a single EC2 host running K3s.
- This project will focus on regional disaster recovery: recovery-region readiness, cross-region data and artifact protection, infrastructure recovery, traffic failover, and measured recovery objectives.
- The projects may share ideas, but this repository should not simply duplicate the existing platform.

## Status

Planning and repository bootstrap. The project name and folder are chosen. The architecture and technology choices below are recommendations, not yet implementation decisions. No AWS resources should be provisioned until the design, region pair, cost estimate, account, and safety boundaries have been reviewed.

## Start here

1. Read [PROJECT_PLAN.md](./PROJECT_PLAN.md) for the full objective, proposed design and technology stack, staged checkpoints, safety guidance, and next decisions.
2. Complete Stage 0 before provisioning any cloud resources.
3. Use the README and plan as the handoff context when continuing in a new session.

## Project outcome

The intended end state is a small, reproducible application platform that can be recovered in a second AWS region. The portfolio evidence should include:

- Infrastructure managed through Terraform.
- An application deployable in primary and recovery regions using Kubernetes, Helm, and GitOps.
- A documented strategy for database, object data, and container-image recovery.
- A controlled failover and planned failback procedure.
- Monitoring of service health and recovery readiness.
- A recovery exercise report with measured RTO and RPO, test evidence, limitations, and lessons learned.

## Important constraints

- The proposed design is a warm standby: recovery infrastructure is ready at reduced capacity. Confirm the design and cost before implementation.
- Multi-AZ high availability and cross-region disaster recovery address different failure scenarios; this project is specifically about regional recovery.
- Recovery objectives are targets until measured. Do not claim an RTO or RPO that has not been demonstrated.
- Backups must be restored in a test exercise to count as validated recovery capability.
- Failback should be deliberate and documented, not an automatic switch that risks data divergence.
- Keep cloud costs controlled. Use a dedicated test account/environment, budget alerts, and explicit cleanup instructions.
- Never commit credentials, secrets, Terraform state/plan files, or account-specific sensitive information.

