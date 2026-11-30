const { nodeReadiness, deploymentReadiness, collectAndPublish, checkImage } = require('../src/clusterReadiness');

test('requires every node to be Ready and at least one node', () => {
  const ready = { status: { conditions: [{ type: 'Ready', status: 'True' }] } };
  expect(nodeReadiness([ready, ready])).toBe(true);
  expect(nodeReadiness([])).toBe(false);
  expect(nodeReadiness([ready, { status: { conditions: [{ type: 'Ready', status: 'False' }] } }])).toBe(false);
  expect(nodeReadiness([{}])).toBe(false);
});

test('publishes the observed values and propagates API and publishing failures', async () => {
  const nodes = { items: [{ status: { conditions: [{ type: 'Ready', status: 'True' }] } }] };
  const workload = { metadata: { generation: 1 }, spec: { replicas: 1 }, status: { observedGeneration: 1, readyReplicas: 0 } };
  const get = jest.fn().mockResolvedValueOnce(nodes).mockResolvedValueOnce(workload);
  const publish = jest.fn().mockResolvedValue({});
  const options = { clusterName: 'test', namespace: 'default', deploymentName: 'app', get, publish };
  await collectAndPublish(options);
  expect(get).toHaveBeenCalledWith('/apis/apps/v1/namespaces/default/deployments/app');
  expect(publish.mock.calls[0][0].MetricData.map((item) => item.Value)).toEqual([1, 0]);
  await expect(collectAndPublish({ ...options, get: jest.fn().mockRejectedValue(new Error('api unavailable')) })).rejects.toThrow('api unavailable');
  const healthyGet = jest.fn().mockResolvedValueOnce(nodes).mockResolvedValueOnce(workload);
  await expect(collectAndPublish({ ...options, get: healthyGet, publish: jest.fn().mockRejectedValue(new Error('publish failed')) })).rejects.toThrow('publish failed');
});

test('requires the current deployment generation and all desired replicas', () => {
  const deployment = {
    metadata: { generation: 2 },
    spec: { replicas: 2 },
    status: { observedGeneration: 2, replicas: 2, readyReplicas: 2, updatedReplicas: 2, availableReplicas: 2 },
  };
  expect(deploymentReadiness(deployment)).toBe(true);
  for (const field of ['readyReplicas', 'updatedReplicas', 'availableReplicas']) {
    expect(deploymentReadiness({ ...deployment, status: { ...deployment.status, [field]: 1 } })).toBe(false);
  }
  expect(deploymentReadiness({ ...deployment, status: { ...deployment.status, observedGeneration: 1 } })).toBe(false);
  expect(deploymentReadiness({ ...deployment, status: { ...deployment.status, replicas: 3 } })).toBe(false);
  expect(deploymentReadiness({ ...deployment, spec: { replicas: 0 } })).toBe(false);
  expect(deploymentReadiness({ ...deployment, status: {} })).toBe(false);
});

test('image check publishes availability and surfaces lookup and publish failures', async () => {
  const digest = `sha256:${'a'.repeat(64)}`;
  const publish = jest.fn().mockResolvedValue({});
  const options = { repositoryName: 'repo', digest, describe: jest.fn().mockResolvedValue({ imageDetails: [{ imageDigest: digest }] }), publish };
  await checkImage(options);
  expect(publish.mock.calls[0][0].MetricData[0].Value).toBe(1);
  expect(publish.mock.calls[0][0].MetricData[0].Dimensions).toEqual([
    { Name: 'Repository', Value: 'repo' },
    { Name: 'Verifier', Value: 'Kubernetes' },
  ]);
  const log = jest.spyOn(console, 'error').mockImplementation(() => {});
  await expect(checkImage({ ...options, describe: jest.fn().mockRejectedValue(new Error('unavailable')) })).rejects.toThrow('could not be verified');
  expect(publish.mock.calls[1][0].MetricData[0].Value).toBe(0);
  await expect(checkImage({ ...options, describe: jest.fn().mockResolvedValue({ imageDetails: [] }) })).rejects.toThrow('could not be verified');
  expect(publish.mock.calls[2][0].MetricData[0].Value).toBe(0);
  await expect(checkImage({ ...options, digest: 'bad' })).rejects.toThrow('valid immutable digest');
  await expect(checkImage({ ...options, publish: jest.fn().mockRejectedValue(new Error('publish failed')) })).rejects.toThrow('publish failed');
  log.mockRestore();
});
