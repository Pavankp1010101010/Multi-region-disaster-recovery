'use strict';

const express = require('express');
const db = require('../db/pool');

const router = express.Router();

// Manually recording a heartbeat (in addition to the optional background
// worker in heartbeatWorker.js) is useful for on-demand RPO checks during a
// recovery exercise: write one just before a disaster is simulated, then
// compare it against the latest heartbeat visible after promotion/restore.
router.post('/heartbeat', async (req, res, next) => {
    const source = (req.body && req.body.source) || process.env.REGION_NAME || 'unknown';
    try {
        const result = await db.query(
            'INSERT INTO dr_heartbeats (source) VALUES ($1) RETURNING id, source, created_at',
            [source]
        );
        res.status(201).json({ heartbeat: result.rows[0] });
    } catch (err) {
        next(err);
    }
});

router.get('/heartbeat/latest', async (req, res, next) => {
    try {
        const result = await db.query(
            'SELECT id, source, created_at FROM dr_heartbeats ORDER BY created_at DESC LIMIT 1'
        );
        if (result.rows.length === 0) {
            return res.status(404).json({ error: 'no heartbeats recorded yet' });
        }
        return res.status(200).json({ heartbeat: result.rows[0] });
    } catch (err) {
        return next(err);
    }
});

module.exports = router;
