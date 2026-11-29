# 0004 — Terraform State Management

## Status
Accepted

## Context

Terraform state must be available, protected, and recoverable itself — losing state or having it drift from reality would undermine the entire "infrastructure recovery" story this project is trying to demonstrate.

## Decision

- Use a **remote Terraform backend** (for example, an S3 bucket with versioning enabled plus a locking mechanism) rather than local state files. State is never committed to source control (enforced via `.gitignore`).
- The state backend itself lives in a **separate, minimal bootstrap configuration** (`infrastructure/bootstrap/`), applied once per environment, so that the backend's own storage is not dependent on the environments it stores state for.
- Enable **versioning** on the state bucket so prior state revisions can be recovered if a bad apply corrupts state.
- Keep **separate state per environment** (primary region, recovery region, and any shared/global resources) so a problem in one environment's state cannot block operations on another.
- Document an explicit **state-recovery procedure**: how to recreate or restore the backend and reconnect existing infrastructure to a fresh or restored state file if the backend itself is lost (for example, using `terraform import` or restoring a prior bucket version).

## Consequences

- **No single point of failure for state within a region**, and a documented path to recover the backend itself, which matters for a project whose whole point is regional recovery.
- **Slightly more setup work** than a single shared state file (a bootstrap step must run first, before any environment can be planned/applied).
- **Discipline required:** contributors must never hand-edit state or commit `.tfstate`/`.tfplan`/populated `.tfvars` files; this is enforced by `.gitignore` and should be checked before every commit.
- **CI must be able to assume the correct identity/role to read the remote backend** (Stage 3.4/6.2), which is itself documented as part of the CI setup rather than left implicit.
