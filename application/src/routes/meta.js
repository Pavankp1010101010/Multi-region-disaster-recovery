'use strict';

const os = require('os');
const express = require('express');

const router = express.Router();

// Non-secret metadata only: which region/environment served this response.
// Useful during a failover exercise to visibly confirm, from the outside,
// which region actually answered a request.
router.get('/meta', (req, res) => {
    res.status(200).json({
        region: process.env.REGION_NAME || 'unknown',
        environment: process.env.APP_ENV || 'unknown',
        hostname: os.hostname(),
        version: process.env.APP_VERSION || 'dev',
    });
});

module.exports = router;
