# Architecture Overview

This document describes the generic, reusable design for the Multi-Region Disaster Recovery project. It is written so that anyone can adapt it to their own AWS account, regions, and domain — no account-specific values, resource IDs, or credentials are referenced here.

See [PROJECT_PLAN.md](../../PROJECT_PLAN.md) for the full rationale, staged checkpoints, and open decisions. See [README.md](../../README.md) for the project summary.

## 1. Component architecture

```mermaid
flowchart TB
    Users((Users))

    subgraph Traffic["Traffic Layer"]
        SWITCH["Operator-selected regional endpoint<br/>(exercise)"]
        R53["Optional future DNS failover<br/>(not implemented)"]
    end

    Users --> SWITCH

    subgraph Primary["Primary Region (example: us-east-1)"]
        direction TB
        ALB1["ALB / Ingress"]
        EKS1["Amazon EKS Cluster<br/>Application Workloads"]
        RDS1[("RDS PostgreSQL<br/>Primary")]
        S31[("S3 Bucket<br/>Versioned")]
        ECR1[("ECR Repository")]
        ALB1 --> EKS1
        EKS1 --> RDS1
        EKS1 --> S31
    end

    subgraph Recovery["Recovery Region (example: us-west-2)"]
        direction TB
        ALB2["ALB / Ingress"]
        EKS2["Amazon EKS Cluster<br/>Warm Standby (reduced capacity)"]
        RDS2[("RDS PostgreSQL<br/>Cross-Region Read Replica")]
        S32[("S3 Bucket<br/>Replication Target")]
        ECR2[("ECR Repository<br/>Replicated Images")]
        ALB2 --> EKS2
        EKS2 --> RDS2
        EKS2 --> S32
    end

    SWITCH -- "normal test traffic" --> ALB1
    SWITCH -. "recovery test traffic" .-> ALB2
    R53 -. "future routing design" .-> SWITCH

    RDS1 -- "async replication" --> RDS2
    S31 -- "cross-region replication" --> S32
    ECR1 -- "image replication" --> ECR2

    subgraph Delivery["Infrastructure & Delivery (region-agnostic)"]
        TF["Terraform<br/>Modules + Environments"]
        GH["CI Pipeline<br/>Build, Scan, Publish"]
        ARGOCD["GitOps Controller<br/>(e.g. Argo CD)"]
    end

    TF -. "provisions" .-> Primary
    TF -. "provisions" .-> Recovery
    GH -- "publishes images" --> ECR1
    ARGOCD -- "deploys app config" --> EKS1
    ARGOCD -- "deploys app config" --> EKS2
```

## 2. Failover sequence

```mermaid
sequenceDiagram
    actor Op as Operator
    participant Client as Test client
    participant Pri as Primary Region
    participant Rec as Recovery Region
    participant DB as Database Replica

    Note over Pri: Regional disaster occurs
    Op->>Pri: Confirm primary unavailable
    Op->>Rec: Verify recovery region readiness
    Op->>DB: Check replica lag / last known good data point
    Op->>DB: Promote read replica to standalone primary
    Op->>Rec: Update application configuration to use promoted DB
    Op->>Rec: Verify application health and data integrity
    Op->>Client: Direct test traffic to recovery endpoint
    Client->>Rec: Verify service externally
    Op->>Rec: Record endpoint recovery time and data point
    Note over Op,Client: DNS failover and resolver caching are not tested
    Note over Op,Rec: Failback is a separate, deliberate, manually planned operation
```

## 3. Design notes

- **Warm standby:** the recovery region keeps its network, cluster, and deployment configuration ready, running at reduced capacity to control cost, rather than being fully cold or fully hot.
- **Data protection is layered:** cross-region database replication provides low RPO; independent backups provide a second, decoupled recovery path in case replication itself is affected.
- **Traffic failover:** the planned exercise switches a test client between regional endpoints. The deployed Route 53 health checks monitor readiness but do not switch traffic. Domain-backed DNS failover is a future, unverified design.
- **Configuration:** Terraform, Helm and CI inputs are parameterized for other accounts and regions; the optional future DNS routing is not implemented in the repository.
- **Reduced capacity in recovery region:** node counts, replica counts, and instance sizes are intentionally smaller in the recovery region until a failover is declared, then scaled up as part of the runbook.

## 4. Where to look next

| Topic | Location |
|---|---|
| Full project plan and stages | [PROJECT_PLAN.md](../../PROJECT_PLAN.md) |
| Terraform modules/environments | `infrastructure/` (added as Stage 3 becomes active) |
| Kubernetes/Helm/GitOps config | `platform/` (added as Stage 4 becomes active) |
| Recovery runbooks | `docs/runbooks/` (added as Stage 8 becomes active) |
| Validation evidence | `docs/validation/` (added as Stage 9 becomes active) |
