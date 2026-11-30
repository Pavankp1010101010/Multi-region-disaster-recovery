'use strict';

const {
    GetBucketVersioningCommand,
    ListObjectVersionsCommand,
    S3Client,
} = require('@aws-sdk/client-s3');

const requiredOptions = [
    'source-bucket',
    'source-region',
    'destination-bucket',
    'destination-region',
    'prefix',
];

function parseArguments(args) {
    const options = {};
    for (let i = 0; i < args.length; i += 2) {
        const name = args[i];
        const value = args[i + 1];
        if (!name || !name.startsWith('--') || !requiredOptions.includes(name.slice(2)) ||
            !value || value.startsWith('--') || Object.hasOwn(options, name.slice(2))) {
            throw new Error('Provide each required --option exactly once with a non-empty value.');
        }
        options[name.slice(2)] = value;
    }
    if (requiredOptions.some((name) => !options[name])) {
        throw new Error(`Required options: ${requiredOptions.map((name) => `--${name}`).join(', ')}.`);
    }
    if (options['source-bucket'] === options['destination-bucket']) {
        throw new Error('Source and destination buckets must be different.');
    }
    return options;
}

function addEntries(inventory, entries, type, limit) {
    for (const entry of entries) {
        if (typeof entry.Key !== 'string' || typeof entry.VersionId !== 'string' ||
            typeof entry.IsLatest !== 'boolean' || !(entry.LastModified instanceof Date) ||
            Number.isNaN(entry.LastModified.getTime())) {
            throw new Error('S3 returned an incomplete version entry.');
        }
        if (type === 'object' && (typeof entry.ETag !== 'string' || typeof entry.Size !== 'number')) {
            throw new Error('S3 returned incomplete object metadata.');
        }
        const record = {
            type,
            versionId: entry.VersionId,
            isLatest: entry.IsLatest,
            lastModified: entry.LastModified.toISOString(),
        };
        if (type === 'object') {
            record.etag = entry.ETag;
            record.size = entry.Size;
        }
        const versions = inventory.get(entry.Key) || [];
        versions.push(record);
        inventory.set(entry.Key, versions);
        limit.count += 1;
        if (limit.count > limit.maximum) {
            throw new Error(`Inventory exceeds ${limit.maximum} versions and delete markers; narrow the prefix.`);
        }
    }
}

async function readInventory(client, bucket, prefix, maximum = 10000) {
    const versioning = await client.send(new GetBucketVersioningCommand({ Bucket: bucket }));
    if (versioning.Status !== 'Enabled') {
        throw new Error(`Bucket ${bucket} must have versioning enabled.`);
    }
    const inventory = new Map();
    const limit = { count: 0, maximum };
    const seenMarkers = new Set();
    let keyMarker;
    let versionIdMarker;
    for (;;) {
        const page = await client.send(new ListObjectVersionsCommand({
            Bucket: bucket,
            Prefix: prefix,
            KeyMarker: keyMarker,
            VersionIdMarker: versionIdMarker,
        }));
        addEntries(inventory, page.Versions || [], 'object', limit);
        addEntries(inventory, page.DeleteMarkers || [], 'delete-marker', limit);
        if (!page.IsTruncated) break;
        if (!page.NextKeyMarker || !page.NextVersionIdMarker) {
            throw new Error(`Bucket ${bucket} returned an incomplete pagination cursor.`);
        }
        const cursor = JSON.stringify([page.NextKeyMarker, page.NextVersionIdMarker]);
        if (seenMarkers.has(cursor)) {
            throw new Error(`Bucket ${bucket} returned a repeated pagination cursor.`);
        }
        seenMarkers.add(cursor);
        keyMarker = page.NextKeyMarker;
        versionIdMarker = page.NextVersionIdMarker;
    }
    for (const [key, versions] of inventory) {
        if (versions.filter((entry) => entry.isLatest).length !== 1) {
            throw new Error(`S3 returned an ambiguous latest version for key ${JSON.stringify(key)}.`);
        }
    }
    return inventory;
}

function classify(sourceVersions, destinationVersions) {
    const source = sourceVersions.find((entry) => entry.isLatest);
    const destination = destinationVersions.find((entry) => entry.isLatest);
    if (!source) return 'absent-in-source';
    if (!destination) return 'absent-in-destination';
    if (source.type !== destination.type) return 'latest-types-differ';
    if (source.type === 'delete-marker') return 'both-latest-delete-markers';
    if (source.etag === destination.etag && source.size === destination.size) {
        return 'latest-metadata-matches-content-unverified';
    }
    return 'latest-metadata-differs';
}

function compareInventories(source, destination) {
    const keys = [...new Set([...source.keys(), ...destination.keys()])].sort();
    return keys.map((key) => {
        const sourceVersions = source.get(key) || [];
        const destinationVersions = destination.get(key) || [];
        return {
            key,
            comparison: classify(sourceVersions, destinationVersions),
            sourceVersions,
            destinationVersions,
        };
    });
}

async function main(args) {
    const options = parseArguments(args);
    const sourceClient = new S3Client({ region: options['source-region'] });
    const destinationClient = new S3Client({ region: options['destination-region'] });
    try {
        const source = await readInventory(sourceClient, options['source-bucket'], options.prefix);
        const destination = await readInventory(destinationClient, options['destination-bucket'], options.prefix);
        console.log(JSON.stringify({
            generatedAt: new Date().toISOString(),
            prefix: options.prefix,
            sourceBucket: options['source-bucket'],
            destinationBucket: options['destination-bucket'],
            warning: 'Read-only inventory; matching metadata does not prove equal content or history. Freeze writers and review every version.',
            objects: compareInventories(source, destination),
        }, null, 2));
    } finally {
        sourceClient.destroy();
        destinationClient.destroy();
    }
}

if (require.main === module) {
    main(process.argv.slice(2)).catch((error) => {
        console.error(`S3 inventory failed: ${error.message}`);
        process.exitCode = 1;
    });
}

module.exports = { parseArguments, readInventory, compareInventories };
