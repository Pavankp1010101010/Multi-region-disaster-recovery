'use strict';

// Integration test setup: requires a reachable PostgreSQL instance
// (see application/docker-compose.yml or .env.example). Applies the schema
// once, then truncates relevant tables before each test for isolation.

const { migrate } = require('../src/db/migrate');
const db = require('../src/db/pool');

beforeAll(async () => {
    await migrate();
});

beforeEach(async () => {
    await db.query('TRUNCATE TABLE items RESTART IDENTITY CASCADE');
    await db.query('TRUNCATE TABLE dr_heartbeats RESTART IDENTITY CASCADE');
});

afterAll(async () => {
    await db.close();
});
