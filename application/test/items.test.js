'use strict';

require('./setup');
const request = require('supertest');
const { createApp } = require('../src/app');

const app = createApp();

describe('items API', () => {
    test('GET /api/items returns an empty list initially', async () => {
        const res = await request(app).get('/api/items');
        expect(res.status).toBe(200);
        expect(res.body.items).toEqual([]);
    });

    test('POST /api/items creates an item', async () => {
        const res = await request(app).post('/api/items').send({ name: 'sample-item-1' });
        expect(res.status).toBe(201);
        expect(res.body.item).toMatchObject({ id: 1, name: 'sample-item-1' });
        expect(res.body.item.created_at).toBeDefined();
    });

    test('POST /api/items rejects an empty name', async () => {
        const res = await request(app).post('/api/items').send({ name: '   ' });
        expect(res.status).toBe(400);
    });

    test('GET /api/items/:id returns a created item', async () => {
        const created = await request(app).post('/api/items').send({ name: 'sample-item-2' });
        const id = created.body.item.id;

        const res = await request(app).get(`/api/items/${id}`);
        expect(res.status).toBe(200);
        expect(res.body.item).toMatchObject({ id, name: 'sample-item-2' });
    });

    test('GET /api/items/:id returns 404 for a missing item', async () => {
        const res = await request(app).get('/api/items/999999');
        expect(res.status).toBe(404);
    });

    test('GET /api/items/:id rejects a non-numeric id', async () => {
        const res = await request(app).get('/api/items/not-a-number');
        expect(res.status).toBe(400);
    });
});

describe('heartbeat API', () => {
    test('GET /api/heartbeat/latest returns 404 when none recorded', async () => {
        const res = await request(app).get('/api/heartbeat/latest');
        expect(res.status).toBe(404);
    });

    test('POST /api/heartbeat records a heartbeat and latest reflects it', async () => {
        const created = await request(app).post('/api/heartbeat').send({ source: 'primary' });
        expect(created.status).toBe(201);
        expect(created.body.heartbeat).toMatchObject({ source: 'primary' });

        const latest = await request(app).get('/api/heartbeat/latest');
        expect(latest.status).toBe(200);
        expect(latest.body.heartbeat).toMatchObject({ source: 'primary' });
    });
});
