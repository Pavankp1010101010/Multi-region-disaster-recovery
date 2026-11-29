'use strict';

// Applies schema.sql (and optionally seed.sql) against the configured
// database. Safe to re-run: schema uses IF NOT EXISTS and seed uses a
// NOT EXISTS guard, so this can run on every deployment/startup.

const fs = require('fs');
const path = require('path');
const { pool, close } = require('./pool');

async function migrate() {
    const schemaPath = path.join(__dirname, '..', '..', 'db', 'schema.sql');
    const schemaSql = fs.readFileSync(schemaPath, 'utf8');
    await pool.query(schemaSql);
    // eslint-disable-next-line no-console
    console.log('Schema applied.');

    if (process.env.SEED_DATA === 'true') {
        const seedPath = path.join(__dirname, '..', '..', 'db', 'seed.sql');
        const seedSql = fs.readFileSync(seedPath, 'utf8');
        await pool.query(seedSql);
        // eslint-disable-next-line no-console
        console.log('Seed data applied.');
    }
}

if (require.main === module) {
    migrate()
        .then(() => close())
        .then(() => process.exit(0))
        .catch((err) => {
            // eslint-disable-next-line no-console
            console.error('Migration failed:', err);
            process.exit(1);
        });
}

module.exports = { migrate };
