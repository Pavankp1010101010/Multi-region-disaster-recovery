# Demo Application

A deliberately small Node.js/Express + PostgreSQL service used to exercise the Multi-Region Disaster Recovery project end-to-end. It exists to demonstrate recovery mechanics (health, data, failover), not to be a feature-rich product.

## What it provides

| Endpoint | Purpose |
|---|---|
| `GET /healthz` | Liveness — process is up. No database dependency, so a slow/unhealthy database does not cause restart loops. |
| `GET /readyz` | Readiness — confirms the database is reachable. Used by Kubernetes readiness probes and can back an external health check (e.g. Route 53). |
| `GET /api/meta` | Non-secret metadata (region name, hostname, version) — useful during a failover exercise to visibly confirm which region answered a request. |
| `GET /api/items` | List items (database-backed read). |
| `GET /api/items/:id` | Get a single item. |
| `POST /api/items` | Create an item (database-backed write), body `{ "name": "..." }`. |
| `POST /api/heartbeat` | Record a timestamped heartbeat row, body `{ "source": "..." }` (optional). |
| `GET /api/heartbeat/latest` | Return the most recent heartbeat. |
| `GET /api/files` | List objects in the configured S3 bucket (requires `S3_BUCKET_NAME`; `503` if unset). |
| `POST /api/files` | Upload a file (multipart field `file`, max 5MB) to S3. |
| `GET /api/files/:key` | Download a previously uploaded file by its key. |

### Why heartbeats?

`dr_heartbeats` is a dedicated, deterministic, timestamped data stream (written either manually via the API or automatically by an optional background worker) used specifically to **measure RPO** during a recovery exercise: record the latest heartbeat timestamp from the primary just before/when a disaster is simulated, then compare it against the latest heartbeat visible in the promoted/restored recovery database. The gap between those two timestamps is the measured data loss.

### Why object storage?

The `/api/files` endpoints exercise the project's S3 cross-region replication path (`infrastructure/modules/s3-storage`) end-to-end, the same way `/api/items` exercises database replication — so object-data recovery isn't just configured infrastructure, it's a demonstrable capability. Authentication to S3 uses IRSA (IAM Roles for Service Accounts) exclusively; no AWS access keys are ever configured in the application.

## Running locally

Requirements: Docker (and Docker Compose), or Node.js 20+ and a local PostgreSQL instance. Object storage (`/api/files`) requires `S3_BUCKET_NAME` to be set and real AWS credentials available (e.g. via `aws configure` or IRSA in-cluster) — it is not required for the rest of the app to run locally.

### Option A — Docker Compose (recommended)

```powershell
cd application
docker compose up --build
```

This starts PostgreSQL and the application together. On first start, the app automatically applies the schema and seed data (`AUTO_MIGRATE` defaults to true). The app listens on `http://localhost:3000`.

Verify it's working:

```powershell
Invoke-RestMethod http://localhost:3000/healthz
Invoke-RestMethod http://localhost:3000/readyz
Invoke-RestMethod http://localhost:3000/api/items
```

Tear down (including the database volume):

```powershell
docker compose down -v
```

### Option B — Run directly with Node.js

```powershell
cd application
cp .env.example .env   # adjust DATABASE_URL to point at your own PostgreSQL instance
npm install
npm run migrate        # applies schema.sql (and seed.sql if SEED_DATA=true)
npm start
```

## Running tests

Tests are integration tests that require a reachable PostgreSQL database (they apply the schema and truncate tables between tests).

```powershell
cd application
# Start a disposable Postgres for testing, e.g.:
docker run -d --name dr-demo-test-pg -e POSTGRES_USER=dr_demo -e POSTGRES_PASSWORD=dr_demo -e POSTGRES_DB=dr_demo -p 5432:5432 postgres:16-alpine

$env:DATABASE_URL = "postgres://dr_demo:dr_demo@localhost:5432/dr_demo"
npm install
npm test

docker rm -f dr-demo-test-pg
```

## Building the container image

```powershell
cd application
docker build -t dr-demo-app:local .
```

The image is a multi-stage build producing a small, non-root runtime image with a built-in `HEALTHCHECK` against `/healthz`.

The GitHub Actions release workflow runs the tests with a disposable PostgreSQL service, audits dependencies, scans the built image, and publishes only after checks pass. See [GitOps release configuration](../platform/gitops/README.md) for cross-region verification and automatic digest promotion.

## Configuration (environment variables)

See [.env.example](.env.example) for the full list. Key variables:

| Variable | Purpose |
|---|---|
| `DATABASE_URL` | PostgreSQL connection string. `pg` also supports discrete `PGHOST`/`PGPORT`/`PGUSER`/`PGPASSWORD`/`PGDATABASE` variables if preferred. |
| `DB_SSL` | Set to `true` when connecting to a database that requires TLS (e.g. Amazon RDS). |
| `REGION_NAME` | Free-text label surfaced in `/api/meta` and as the `source` on auto-generated heartbeats — set this to identify which region a deployment is running in. |
| `AUTO_MIGRATE` | When not explicitly `false`, the app applies the schema on startup. Set to `false` in environments where migrations should run as a separate, explicit step (e.g. a Kubernetes Job running `npm run migrate`). |
| `SEED_DATA` | When `true`, deterministic sample items are inserted if not already present. |
| `ENABLE_HEARTBEAT` / `HEARTBEAT_INTERVAL_MS` | Enable/configure the optional background heartbeat writer. |
| `S3_BUCKET_NAME` | Enables `/api/files` when set. No credentials are configured alongside it — the AWS SDK's default credential provider chain picks up IRSA credentials automatically in-cluster. |
| `AWS_REGION` | Region of the S3 bucket. |

No real secrets are required to run this application locally; `.env` itself is gitignored and must never be committed.
