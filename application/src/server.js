'use strict';

const { createApp } = require('./app');
const heartbeatWorker = require('./heartbeatWorker');
const { migrate } = require('./db/migrate');

const port = Number(process.env.PORT || 3000);
const app = createApp();

// Convenient for local development/demo: apply schema (and optional seed
// data) automatically on startup. In a production-style deployment, prefer
// running migrations as an explicit, separate step (e.g. a Kubernetes Job
// running `npm run migrate`) and set AUTO_MIGRATE=false here.
async function start() {
    if (process.env.AUTO_MIGRATE !== 'false') {
        await migrate();
    }

    const server = app.listen(port, () => {
        // eslint-disable-next-line no-console
        console.log(`dr-demo-app listening on port ${port} (region=${process.env.REGION_NAME || 'unknown'})`);
        heartbeatWorker.start();
    });

    return server;
}

let server;
start()
    .then((s) => {
        server = s;
    })
    .catch((err) => {
        // eslint-disable-next-line no-console
        console.error('Failed to start application:', err);
        process.exit(1);
    });

function shutdown(signal) {
    // eslint-disable-next-line no-console
    console.log(`Received ${signal}, shutting down gracefully.`);
    heartbeatWorker.stop();
    if (server) {
        server.close(() => process.exit(0));
        setTimeout(() => process.exit(1), 10000).unref();
    } else {
        process.exit(0);
    }
}

process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
