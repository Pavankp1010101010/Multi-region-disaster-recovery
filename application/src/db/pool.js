'use strict';

const { Pool } = require('pg');

// pg's Pool reads standard PG* environment variables (PGHOST, PGPORT, PGUSER,
// PGPASSWORD, PGDATABASE) or a single DATABASE_URL automatically when no
// config object is passed. This keeps the app free of hardcoded connection
// details so it can run locally, in CI, or against a managed database (e.g.
// Amazon RDS) just by changing environment variables / Kubernetes secrets.
const sslEnabled = process.env.DB_SSL === 'true';

const pool = new Pool({
    connectionString: process.env.DATABASE_URL,
    ssl: sslEnabled ? { rejectUnauthorized: false } : false,
    max: Number(process.env.DB_POOL_MAX || 10),
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 5000,
});

pool.on('error', (err) => {
    // Prevents an idle client error from crashing the whole process.
    // eslint-disable-next-line no-console
    console.error('Unexpected error on idle database client', err);
});

async function query(text, params) {
    return pool.query(text, params);
}

async function checkConnection() {
    await pool.query('SELECT 1');
}

async function close() {
    await pool.end();
}

module.exports = { pool, query, checkConnection, close };
