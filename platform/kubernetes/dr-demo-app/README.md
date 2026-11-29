# dr-demo-app Helm Chart

Deploys the [demo application](../../../application/README.md) to a Kubernetes cluster, with:

- Liveness (`/healthz`) and readiness (`/readyz`) probes.
- Resource requests/limits.
- A zero-downtime rolling update strategy (`maxUnavailable: 0, maxSurge: 1`).
- A PodDisruptionBudget (when running more than one replica).
- An optional ALB Ingress (requires the [AWS Load Balancer Controller](../README.md) installed in the cluster).
- An optional **bundled, ephemeral PostgreSQL** — a temporary bridge so the app can be deployed and become healthy before Stage 5 wires in a managed, cross-region-replicated RDS database. Not for production use: no persistent volume, no backups.

## Usage

```powershell
# Primary environment
helm upgrade --install dr-demo-app . -f values-primary.yaml \
  --set image.repository=<your-account-id>.dkr.ecr.<primary-region>.amazonaws.com/dr-demo-app

# Recovery environment (reduced capacity warm standby)
helm upgrade --install dr-demo-app . -f values-recovery.yaml \
  --set image.repository=<your-account-id>.dkr.ecr.<recovery-region>.amazonaws.com/dr-demo-app
```

## Migrating off the bundled Postgres (Stage 5)

Once a managed database is available:

1. Create a Kubernetes Secret containing a `database-url` key with the real connection string (never commit this).
2. Set `bundledPostgres.enabled: false` and `externalDatabase.secretName: <your-secret-name>`.
3. Upgrade the release. The app switches from discrete `PG*` env vars (bundled Postgres) to a single `DATABASE_URL` (external database) automatically — no chart changes needed.

## Values

See [values.yaml](values.yaml) for the full, documented default values, and [values-primary.yaml](values-primary.yaml) / [values-recovery.yaml](values-recovery.yaml) for per-environment overrides.
