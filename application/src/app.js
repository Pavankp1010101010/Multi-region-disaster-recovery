'use strict';

const express = require('express');
const healthRoutes = require('./routes/health');
const itemsRoutes = require('./routes/items');
const metaRoutes = require('./routes/meta');
const heartbeatRoutes = require('./routes/heartbeat');
const filesRoutes = require('./routes/files');

function createApp() {
    const app = express();

    app.disable('x-powered-by');
    app.use(express.json());

    app.use('/', healthRoutes);
    app.use('/api', itemsRoutes);
    app.use('/api', metaRoutes);
    app.use('/api', heartbeatRoutes);
    app.use('/api', filesRoutes);

    // 404 handler
    app.use((req, res) => {
        res.status(404).json({ error: 'not found' });
    });

    // Centralized error handler: avoid leaking internal error details.
    // eslint-disable-next-line no-unused-vars
    app.use((err, req, res, next) => {
        // eslint-disable-next-line no-console
        console.error('Unhandled error:', err);
        res.status(500).json({ error: 'internal server error' });
    });

    return app;
}

module.exports = { createApp };
