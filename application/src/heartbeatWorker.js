'use strict';

const db = require('./db/pool');

let timer = null;

// Optional background heartbeat: when enabled, writes a timestamped row
// every HEARTBEAT_INTERVAL_MS. This creates a steady stream of deterministic,
// timestamped writes that make it possible to measure real RPO during a
// recovery exercise (last heartbeat in the old primary vs. last heartbeat
// visible after promotion/restore in the recovery region).
function start() {
    if (process.env.ENABLE_HEARTBEAT !== 'true') {
        return;
    }
    const intervalMs = Number(process.env.HEARTBEAT_INTERVAL_MS || 10000);
    const source = process.env.REGION_NAME || 'unknown';

    timer = setInterval(async () => {
        try {
            await db.query('INSERT INTO dr_heartbeats (source) VALUES ($1)', [source]);
        } catch (err) {
            // eslint-disable-next-line no-console
            console.error('Heartbeat write failed:', err.message);
        }
    }, intervalMs);

    // Do not keep the Node.js process alive solely because of this timer.
    timer.unref();
}

function stop() {
    if (timer) {
        clearInterval(timer);
        timer = null;
    }
}

module.exports = { start, stop };
