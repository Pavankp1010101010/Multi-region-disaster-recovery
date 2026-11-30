'use strict';

jest.mock('@aws-sdk/client-s3', () => {
    const actual = jest.requireActual('@aws-sdk/client-s3');
    return {
        ...actual,
        S3Client: jest.fn().mockImplementation(() => ({
            send: jest.fn(),
        })),
    };
});

const request = require('supertest');
const { createApp } = require('../src/app');

describe('files API (S3-backed, mocked)', () => {
    const originalBucket = process.env.S3_BUCKET_NAME;

    afterEach(() => {
        process.env.S3_BUCKET_NAME = originalBucket;
        jest.clearAllMocks();
    });

    test('GET /api/files returns 503 when S3_BUCKET_NAME is not configured', async () => {
        delete process.env.S3_BUCKET_NAME;
        // Re-require to pick up the env change, since bucketName is read at module load.
        jest.resetModules();
        // eslint-disable-next-line global-require
        const { createApp: freshCreateApp } = require('../src/app');
        const app = freshCreateApp();

        const res = await request(app).get('/api/files');
        expect(res.status).toBe(503);
        expect(res.body.error).toMatch(/not configured/);
    });

    test('GET /api/files lists objects when configured', async () => {
        process.env.S3_BUCKET_NAME = 'test-bucket';
        jest.resetModules();
        // eslint-disable-next-line global-require
        const { S3Client } = require('@aws-sdk/client-s3');

        const mockSend = jest.fn().mockResolvedValue({
            Contents: [{ Key: 'example.txt', Size: 123, LastModified: new Date('2026-01-01') }],
        });
        S3Client.mockImplementation(() => ({ send: mockSend }));

        // Required after mockImplementation is set, since routes/files.js
        // constructs its S3Client singleton at module-load time.
        // eslint-disable-next-line global-require
        const { createApp: freshCreateApp } = require('../src/app');
        const app = freshCreateApp();
        const res = await request(app).get('/api/files');
        expect(res.status).toBe(200);
        expect(res.body.files).toHaveLength(1);
        expect(res.body.files[0].key).toBe('example.txt');
    });
});
