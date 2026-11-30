# Project Plan: Multi-Region Disaster Recovery

## 1. Purpose and scope

Build a small web service that normally runs in a primary AWS region and can be recovered in a second AWS region when the primary region is unavailable.

The core demonstration is:

> Detect or declare a regional disaster → bring the recovery environment online → promote or restore data → switch traffic → verify service and data → record measured recovery time and data loss.

The project is about **regional infrastructure and service recovery**, not only Kubernetes pod resilience. It should show how infrastructure, application artifacts, data, traffic routing, operational procedures, and validation work together.

### Relationship to the existing project

The existing project at `C:\Users\JGVC36\Documents\Personal\Project\aws-gitops-platform` is an AWS GitOps delivery platform using one EC2 host running K3s. Its documented features include Terraform, GitHub Actions, ECR, Argo CD, monitoring, and PostgreSQL backup/restore. It explicitly is not a highly available production design.

This new project has a different primary problem to solve:

- Existing project: repeatable application delivery and host/database operations.
- New project: recover service and infrastructure in another region after a regional outage.

Reuse applicable lessons and patterns, but keep this project’s scope and evidence centered on cross-region disaster recovery.

## 2. Objectives and success criteria

### Provisional recovery objectives

These are initial test goals only; measure actual results and revise based on evidence:

- **RTO target:** restore service within 60 minutes.
- **RPO target:** no more than 15 minutes of data loss.

RTO means the elapsed time until the recovered service is verified as usable. RPO means the amount of recent committed data that may be missing after recovery. Clearly document how each is measured.

### Success criteria

The project is successful when:

1. The primary and recovery environments are reproducible through documented infrastructure and deployment workflows.
2. The recovery region can run the application and access recovered data.
3. Application images and any required object data are available in the recovery region.
4. A controlled recovery test follows a runbook and verifies both service health and data integrity.
5. A separate backup restore test succeeds.
6. Measured RTO/RPO, test evidence, limitations, and cleanup are documented.
7. Failback is treated as a deliberate, tested operation rather than an unsafe automatic switch.

## 3. Proposed architecture

This is the recommended starting design, not a final commitment. Validate it for cost, operational complexity, and AWS service behavior before building.

```text
                              Users
                                |
                    Route 53 failover routing
                       /                  \
             Primary AWS region      Recovery AWS region
             ┌─────────────────┐    ┌──────────────────┐
             │ ALB / Ingress   │    │ ALB / Ingress    │
             │ EKS cluster     │    │ EKS warm standby │
             │ App workloads   │    │ App workloads    │
             │                 │    │                  │
             │ RDS PostgreSQL  ├───►│ Cross-region DB  │
             │ S3 object data  ├───►│ Replicated S3    │
             │ ECR images      ├───►│ Replicated ECR   │
             └─────────────────┘    └──────────────────┘
                     \                    /
                      Terraform + GitOps
```

### Proposed regional roles

- **Primary region:** serves normal traffic.
- **Recovery region:** has its required network, cluster, deployment configuration, and data recovery path available, with reduced application capacity where practical.
- **Application:** a deliberately small demo service with at least one database-backed operation; keep product features secondary to the DR demonstration.
- **Database:** proposed Amazon RDS for PostgreSQL primary with a cross-region read replica to promote during failover. Also keep backups as an independent recovery path.
- **Object data:** if the application stores files, use S3 versioning and cross-region replication; otherwise document that object-data recovery is out of scope.
- **Container images:** make immutable application images available in both regions, for example through ECR replication, and verify image availability before a DR test.
- **Traffic:** Route 53 health checks/failover routing or a controlled documented DNS change. Define the human decision point and verify DNS caching effects.
- **Infrastructure:** Terraform for regional resources; separate state/configuration carefully and document how to recover access to state.
- **Application delivery:** Helm and Argo CD to keep the application configuration consistent across clusters.
- **Recovery:** explicitly validate application, database, and dependent services before sending traffic to the recovery region.
- **Failback:** a separately planned return/migration after the primary region is healthy. Do not automatically switch back without a safe data reconciliation strategy.

## 4. Proposed technology stack

| Concern | Proposed technology |
|---|---|
| Cloud | AWS |
| Infrastructure as Code | Terraform |
| Kubernetes | Amazon EKS in two AWS regions |
| Containerization | Docker |
| Application packaging | Helm |
| GitOps | Argo CD |
| CI/CD | GitHub Actions with AWS OIDC federation; avoid long-lived cloud credentials |
| Database | Amazon RDS for PostgreSQL with cross-region read replica, plus tested backups |
| Object storage | Amazon S3 with versioning and cross-region replication if needed |
| Container images | Amazon ECR with cross-region availability/replication |
| Traffic failover | Route 53 health checks and failover routing, subject to design validation |
| Monitoring | CloudWatch; Prometheus/Grafana for Kubernetes and application views as appropriate |
| Security/validation | Trivy, Terraform format/validate/lint, and Kubernetes manifest scanning |
| Documentation | Markdown, architecture/data-flow diagrams, runbooks, and test evidence |

Tools and managed services are recommendations. Confirm versions, service constraints, region availability, and cost before implementation.

## 5. Repository organization

Keep the project easy to browse. Add folders as their stages become active; avoid empty placeholder trees.

```text
Multi-Region-Disaster-Recovery/
├── README.md
├── PROJECT_PLAN.md
├── application/             # Small demo app, tests, DB schema, local setup
├── docs/
│   ├── architecture/        # Architecture and traffic/data-flow diagrams
│   ├── decisions/           # Concise records of important design choices
│   ├── runbooks/            # Failover, restore, failback, cleanup
│   └── validation/          # Test plans, reports, measured evidence
├── infrastructure/
│   ├── modules/             # Reusable Terraform modules
│   ├── environments/        # Primary/recovery regional configuration
│   └── bootstrap/           # State/bootstrap setup guidance
├── platform/
│   ├── kubernetes/          # Helm charts and cluster configuration
│   ├── gitops/              # Argo CD desired state
│   └── observability/       # Dashboards and alerts
├── scripts/                 # Safe, repeatable helper scripts
└── .github/
    └── workflows/           # CI, validation, and image publishing
```

## 6. Stages and nested checkpoints

A stage is complete only when its checkpoint can be demonstrated. Files existing is not sufficient evidence.

### Stage 0 — Define scope and safety boundaries

- **0.1:** Choose two AWS regions and state why they are appropriate.
- **0.2:** Define the disaster scenario and what “service restored” means.
- **0.3:** Set provisional RTO/RPO objectives and measurement method.
- **0.4:** List what is in scope: application, database, files, images, DNS, secrets/configuration, infrastructure state, and external dependencies.
- **0.5:** Select a dedicated test account/environment and establish budget alerts and a cleanup approach.
- **Checkpoint:** A scope and safety document identifies the region pair, scenario, recovery targets, cost controls, and exclusions. No cloud resources are provisioned before this checkpoint is reviewed.

### Stage 1 — Organize the repository and finalize the design

- **1.1:** Keep this README as the project entry point and maintain this plan as the working roadmap.
- **1.2:** Create architecture, request-flow, and data-flow diagrams.
- **1.3:** Record design decisions: warm standby, database recovery method, DNS switching, state management, and manual failback.
- **1.4:** Document important trade-offs and known limitations.
- **Checkpoint:** A new contributor can explain the recovery sequence and major design choices from the docs.

### Stage 2 — Build the demo application and local validation

- **2.1:** Implement a small service with a health/readiness endpoint.
- **2.2:** Add a database-backed operation and deterministic test data.
- **2.3:** Add unit/integration tests and a reproducible container build.
- **2.4:** Document local startup and test instructions.
- **Checkpoint:** The app works locally, automated tests pass, and the image can be built reproducibly without AWS.

### Stage 3 — Create secure, repeatable infrastructure foundations

- **3.1:** Implement Terraform modules for networking, IAM, cluster prerequisites, and required regional services.
- **3.2:** Configure distinct primary and recovery region environments.
- **3.3:** Plan remote Terraform state with encryption, versioning, access controls, and a documented state-recovery approach.
- **3.4:** Add CI checks for formatting, validation, security scanning, and plan review.
- **Checkpoint:** Regional foundations are described and validated through code; no undocumented console-only dependency blocks recovery.

### Stage 4 — Deploy Kubernetes and the app in both regions

- **4.1:** Provision the primary EKS cluster and deploy the app.
- **4.2:** Provision the recovery cluster with reduced capacity, as cost and recovery goals permit.
- **4.3:** Use Helm and Argo CD for repeatable deployment and configuration.
- **4.4:** Configure probes, resource requests/limits, disruption behavior, and safe application rollouts.
- **4.5:** Verify that cluster/application prerequisites are available in the recovery region.
- **Checkpoint:** The primary serves the demo app, and the recovery deployment can be brought to a healthy state using documented procedures.

### Stage 5 — Protect and replicate state

- **5.1:** Configure the PostgreSQL primary and cross-region replica, subject to AWS capabilities and selected regions.
- **5.2:** Configure independent backups and perform a restore test.
- **5.3:** Configure S3 versioning and replication if user files are in scope.
- **5.4:** Replicate or otherwise publish immutable container images to the recovery region.
- **5.5:** Define how secrets/configuration are securely available in recovery without committing them to Git.
- **Checkpoint:** Replication can be observed, a recovery copy is available, and restored data passes integrity checks. Document uncovered data and dependencies.

### Stage 6 — Automate delivery and verify security

- **6.1:** Add CI for tests, image build, and dependency/container scanning.
- **6.2:** Authenticate GitHub Actions to AWS using OIDC and least privilege.
- **6.3:** Publish immutable image identifiers; avoid mutable-only deployment references.
- **6.4:** Deploy changes through GitOps and confirm the same release can run in either region.
- **6.5:** Add infrastructure and Kubernetes configuration checks.
- **Checkpoint:** A code change follows a repeatable, auditable path to either region; invalid or unsafe changes are blocked by checks.

### Stage 7 — Add recovery observability

- **7.1:** Track request success, latency, and application health.
- **7.2:** Track cluster/node health and recovery deployment readiness.
- **7.3:** Track database replica lag/state and relevant object/image replication status.
- **7.4:** Add alerts for primary health and recovery readiness, with actionable runbook links.
- **7.5:** Create a recovery dashboard.
- **Checkpoint:** An operator can identify primary service health and whether the recovery path is ready, without relying on guesswork.

### Stage 8 — Write and rehearse failover

**Current exercise decision:** use an operator-directed switch between isolated
regional services through private Kubernetes port-forwards. This can measure
the private recovery path but does not demonstrate public endpoint routing,
DNS failover, a stable public hostname, or resolver-cache behavior. Those
portions of the checkpoint remain unverified until separately exercised.

- **8.1:** Define disaster declaration criteria, operator authority, and deployment freeze steps.
- **8.2:** Confirm replica status/lag and record the recovery data point.
- **8.3:** Promote the database replica or follow the selected restore procedure.
- **8.4:** Update/verify application configuration and validate the app and data before traffic switching.
- **8.5:** Switch Route 53 traffic or execute the documented DNS change.
- **8.6:** Verify service from outside the recovery region and record timestamps.
- **Checkpoint:** A controlled exercise completes from the runbook; actual RTO/RPO and deviations are recorded.

### Stage 9 — Test backup recovery, failure cases, and failback

- **9.1:** Test backup restoration independently of replica promotion.
- **9.2:** Run a controlled DR exercise in a test environment without impacting real users or production systems.
- **9.3:** Test planned failback, including data synchronization/reconciliation and traffic return.
- **9.4:** Record gaps and update architecture/runbooks.
- **9.5:** Repeat failed tests after correcting issues.
- **Checkpoint:** Evidence reports actual recovery time/data loss, validates data integrity, and lists remaining limitations and lessons.

### Stage 10 — Publish a portfolio-quality project

- **10.1:** Complete setup, deployment, DR exercise, failback, and cleanup instructions.
- **10.2:** Publish architecture diagrams and sanitized execution evidence.
- **10.3:** Document expected costs, budget alerts, and resources that must be removed to stop charges.
- **10.4:** Scan for credentials, secrets, state/plan files, personal data, and account-specific identifiers.
- **10.5:** Provide a concise demo of normal deployment, a controlled failure/recovery, and measured results.
- **Checkpoint:** A reviewer can understand the design, reproduce safe portions, inspect evidence, and see honest measured outcomes and limitations.

## 7. Recovery runbook outline

The eventual failover runbook should include:

1. Scope and prerequisites, including who can declare the disaster.
2. Safety checks and deployment freeze.
3. Primary failure confirmation and recovery-region readiness checks.
4. Latest known data point, database replica lag, and decision to promote versus restore.
5. Database promotion/restore and application configuration update.
6. Application health, dependency, and data-integrity verification.
7. Traffic switch and external verification.
8. Timestamp capture and RTO/RPO calculation.
9. Communication and evidence collection.
10. Failback plan reference; no automatic return to primary.
11. Cleanup and post-exercise review.

## 8. Cost and operational safety

Two EKS regions, load balancers, databases, storage replication, logging, and data transfer can be expensive. Before creating resources:

- Estimate cost for the selected regions and standby capacity.
- Use a dedicated non-production account/environment where possible.
- Configure budget alerts, but do not assume an alert is a hard spending cap.
- Avoid public exposure unless necessary; use least-privilege IAM.
- Inspect Terraform plans and account/region targets before apply or destroy.
- Tag resources and maintain an explicit inventory/cleanup checklist.
- Test destructive or failover procedures only in an isolated exercise environment.
- Clean up deliberately after each test and verify resources are gone.
- Never commit credentials, secrets, Terraform state/plan files, or sensitive account data.

## 9. Decisions still required

These are intentionally open. Resolve them in Stage 0/1 rather than silently assuming:

1. Which two AWS regions will be used?
2. Which AWS account/environment is safe and available for exercises?
3. What monthly/test budget is acceptable?
4. Is warm standby still the preferred recovery model after cost estimation?
5. Is EKS required for the portfolio objective, or should the first version use a lower-cost Kubernetes setup and add EKS later?
6. Will database failover use an RDS cross-region read replica, backup restore, or both?
7. Will DNS failover be automated by Route 53 health checks, operator-triggered, or a combination?
8. Will the demo application store object files, or should S3 recovery be documented as an optional extension?
9. What RTO/RPO targets are realistic after region/service constraints and costs are reviewed?

## 10. First action when resuming

Start at **Stage 0**, not by provisioning EKS. Review the project scope and answer the open decisions above, beginning with account/environment, region pair, and acceptable cost. Then finalize the architecture and add the Stage 0 safety/scope document before creating cloud resources.
