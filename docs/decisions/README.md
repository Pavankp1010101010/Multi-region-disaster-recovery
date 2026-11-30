# Design Decisions

Concise, ADR-style records of the important design choices for this project, per [PROJECT_PLAN.md](../../PROJECT_PLAN.md) Stage 0/1. Each record captures the context, the decision, and the accepted trade-offs/consequences.

| # | Decision |
|---|---|
| [0000](0000-scope-and-safety.md) | Scope and safety: region pair, disaster scenario, recovery objectives, in/out of scope, cost controls |
| [0001](0001-warm-standby.md) | Warm standby recovery model |
| [0002](0002-database-recovery-method.md) | Database recovery method: cross-region replica + independent backups |
| [0003](0003-dns-failover-approach.md) | Traffic approach: private operator-directed rehearsal; future DNS failover |
| [0004](0004-terraform-state-management.md) | Terraform state management |
| [0005](0005-manual-failback.md) | Manual, deliberate failback |

See also: [LIMITATIONS.md](LIMITATIONS.md) for known trade-offs and what this project intentionally does not cover, and [docs/architecture/README.md](../architecture/README.md) for the architecture and flow diagrams.
