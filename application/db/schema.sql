-- Schema for the DR demo application.
-- Applied by src/db/migrate.js. Safe to run multiple times (IF NOT EXISTS).

CREATE TABLE IF NOT EXISTS items (
    id          SERIAL PRIMARY KEY,
    name        TEXT NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Heartbeats are written periodically by the running application (when enabled)
-- and are used as a deterministic, timestamped data point to measure RPO:
-- compare the latest heartbeat visible in the primary database against the
-- latest heartbeat visible in the promoted/restored recovery database.
CREATE TABLE IF NOT EXISTS dr_heartbeats (
    id          BIGSERIAL PRIMARY KEY,
    source      TEXT NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_dr_heartbeats_created_at ON dr_heartbeats (created_at DESC);
