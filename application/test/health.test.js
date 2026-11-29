'use strict';

require('./setup');
const request = require('supertest');
const { createApp } = require('../src/app');

const app = createApp();

describe('health endpoints', () => {
    test('GET /healthz returns 200 without touching the database', async () => {
        const res = await request(app).get('/healthz');
        expect(res.status).toBe(200);
        expect(res.body).toEqual({ status: 'ok' });
    });

    test('GET /readyz returns 200 when the database is reachable', async () => {
        const res = await request(app).get('/readyz');
        expect(res.status).toBe(200);
        expect(res.body.status).toBe('ready');
    });
});

describe('meta endpoint', () => {
    test('GET /api/meta returns non-secret identifying information', async () => {
        const res = await request(app).get('/api/meta');
        expect(res.status).toBe(200);
        expect(res.body).toHaveProperty('region');
        expect(res.body).toHaveProperty('hostname');
    });
});
