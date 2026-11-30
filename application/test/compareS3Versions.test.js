'use strict';

const {
    GetBucketVersioningCommand,
    ListObjectVersionsCommand,
} = require('@aws-sdk/client-s3');
const {
    parseArguments,
    readInventory,
    compareInventories,
} = require('../scripts/compare-s3-versions');

const objectVersion = (key, versionId, isLatest = true) => ({
    Key: key,
    VersionId: versionId,
    IsLatest: isLatest,
    LastModified: new Date('2026-01-01T00:00:00Z'),
    ETag: '"example"',
    Size: 5,
});

test('requires a bounded prefix and distinct buckets', () => {
    expect(() => parseArguments([
        '--source-bucket', 'same',
        '--source-region', 'example-1',
        '--destination-bucket', 'same',
        '--destination-region', 'example-2',
        '--prefix', 'drill/',
    ])).toThrow('different');
    expect(() => parseArguments([
        '--source-bucket', 'source',
        '--source-region', 'example-1',
        '--destination-bucket', 'destination',
        '--destination-region', 'example-2',
    ])).toThrow('Required options');
});

test('reads paginated versions and delete markers without writes', async () => {
    const client = {
        send: jest.fn()
            .mockResolvedValueOnce({ Status: 'Enabled' })
            .mockResolvedValueOnce({
                Versions: [objectVersion('drill/a', 'v1')],
                IsTruncated: true,
                NextKeyMarker: 'drill/a',
                NextVersionIdMarker: 'v1',
            })
            .mockResolvedValueOnce({
                DeleteMarkers: [{
                    Key: 'drill/b',
                    VersionId: 'v2',
                    IsLatest: true,
                    LastModified: new Date('2026-01-01T00:00:00Z'),
                }],
                IsTruncated: false,
            }),
    };
    const inventory = await readInventory(client, 'source', 'drill/');
    expect(client.send.mock.calls[0][0]).toBeInstanceOf(GetBucketVersioningCommand);
    expect(client.send.mock.calls[1][0]).toBeInstanceOf(ListObjectVersionsCommand);
    expect(client.send.mock.calls[2][0].input).toMatchObject({
        KeyMarker: 'drill/a',
        VersionIdMarker: 'v1',
    });
    expect(inventory.get('drill/b')[0].type).toBe('delete-marker');
});

test('rejects suspended versioning and inventories above the safety limit', async () => {
    await expect(readInventory({ send: jest.fn().mockResolvedValue({ Status: 'Suspended' }) }, 'source', 'drill/'))
        .rejects.toThrow('versioning enabled');
    const client = {
        send: jest.fn()
            .mockResolvedValueOnce({ Status: 'Enabled' })
            .mockResolvedValueOnce({ Versions: [objectVersion('drill/a', 'v1')], IsTruncated: false }),
    };
    await expect(readInventory(client, 'source', 'drill/', 0)).rejects.toThrow('exceeds');
});

test('distinguishes missing keys, delete markers and unverified metadata matches', () => {
    const currentObject = { type: 'object', isLatest: true, etag: '"example"', size: 5 };
    const currentDelete = { type: 'delete-marker', isLatest: true };
    const source = new Map([
        ['a', [currentObject]],
        ['b', [currentDelete]],
        ['c', [currentObject]],
    ]);
    const destination = new Map([
        ['a', [currentObject]],
        ['b', [currentObject]],
        ['d', [currentDelete]],
    ]);
    expect(compareInventories(source, destination).map((entry) => entry.comparison)).toEqual([
        'latest-metadata-matches-content-unverified',
        'latest-types-differ',
        'absent-in-destination',
        'absent-in-source',
    ]);
});
