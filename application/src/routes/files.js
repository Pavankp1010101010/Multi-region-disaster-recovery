'use strict';

const express = require('express');
const multer = require('multer');
const {
    S3Client,
    PutObjectCommand,
    GetObjectCommand,
    ListObjectsV2Command,
} = require('@aws-sdk/client-s3');

const router = express.Router();

// In-memory storage: files are small, and the pod's filesystem is
// read-only (see platform/kubernetes/dr-demo-app securityContext) so
// buffering in memory before the S3 upload is the simplest safe option for
// this demo's expected uploaded-file size.
const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

// The AWS SDK's default credential provider chain automatically discovers
// IRSA (IAM Roles for Service Accounts) credentials from the
// AWS_WEB_IDENTITY_TOKEN_FILE / AWS_ROLE_ARN environment variables that EKS
// injects into the pod when its ServiceAccount is annotated with an IAM
// role ARN — no static credentials are configured here or anywhere else in
// this application.
const s3 = new S3Client({ region: process.env.AWS_REGION || process.env.S3_REGION });
const bucketName = process.env.S3_BUCKET_NAME;

function requireBucketConfigured(req, res, next) {
    if (!bucketName) {
        return res.status(503).json({ error: 'object storage is not configured (S3_BUCKET_NAME unset)' });
    }
    return next();
}

router.get('/files', requireBucketConfigured, async (req, res, next) => {
    try {
        const result = await s3.send(new ListObjectsV2Command({ Bucket: bucketName, MaxKeys: 100 }));
        const files = (result.Contents || []).map((obj) => ({
            key: obj.Key,
            size: obj.Size,
            lastModified: obj.LastModified,
        }));
        res.status(200).json({ files });
    } catch (err) {
        next(err);
    }
});

router.post('/files', requireBucketConfigured, upload.single('file'), async (req, res, next) => {
    if (!req.file) {
        return res.status(400).json({ error: 'multipart field "file" is required' });
    }
    const key = `${Date.now()}-${req.file.originalname}`;
    try {
        await s3.send(new PutObjectCommand({
            Bucket: bucketName,
            Key: key,
            Body: req.file.buffer,
            ContentType: req.file.mimetype,
        }));
        return res.status(201).json({ file: { key, size: req.file.size } });
    } catch (err) {
        return next(err);
    }
});

router.get('/files/:key', requireBucketConfigured, async (req, res, next) => {
    try {
        const result = await s3.send(new GetObjectCommand({ Bucket: bucketName, Key: req.params.key }));
        res.setHeader('Content-Type', result.ContentType || 'application/octet-stream');
        result.Body.pipe(res);
    } catch (err) {
        if (err.name === 'NoSuchKey') {
            return res.status(404).json({ error: 'file not found' });
        }
        return next(err);
    }
});

module.exports = router;
