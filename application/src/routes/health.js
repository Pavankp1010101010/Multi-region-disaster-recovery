'use strict';

const express = require('express');
const db = require('../db/pool');

const router = express.Router();

// Liveness: process is up and able to respond. Deliberately has no database
// dependency so a slow/unhealthy database does not cause Kubernetes to kill
// and restart otherwise-healthy application pods.
router.get('/healthz', (req, res) => {
    res.status(200).json({ status: 'ok' });
});

// Readiness: the application can actually serve traffic, including reaching
// its database. Used by Kubernetes readiness probes and by external
// synthetic checks (e.g. Route 53 health checks) to decide whether a region
// should receive traffic.
router.get('/readyz', async (req, res) => {
    try {
        await db.checkConnection();
        res.status(200).json({ status: 'ready' });
    } catch (err) {
        res.status(503).json({ status: 'not-ready', error: err.message });
    }
});

module.exports = router;
