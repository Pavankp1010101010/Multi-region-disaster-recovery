const fs = require('fs');
const https = require('https');
const { CloudWatchClient, PutMetricDataCommand } = require('@aws-sdk/client-cloudwatch');
const { ECRClient, DescribeImagesCommand } = require('@aws-sdk/client-ecr');

function nodeReadiness(nodes) {
  return nodes.length > 0 && nodes.every((node) =>
    (node.status?.conditions || []).some((condition) => condition.type === 'Ready' && condition.status === 'True')
  );
}

function deploymentReadiness(deployment) {
  const desired = deployment.spec?.replicas ?? 1;
  const status = deployment.status || {};
  return desired > 0 &&
    status.observedGeneration >= deployment.metadata.generation &&
    (status.readyReplicas || 0) >= desired &&
    (status.availableReplicas || 0) >= desired &&
    (status.updatedReplicas || 0) >= desired &&
    status.replicas === status.updatedReplicas;
}

function requestKubernetes(path, token, ca) {
  return new Promise((resolve, reject) => {
    const request = https.get({
      hostname: process.env.KUBERNETES_SERVICE_HOST,
      port: process.env.KUBERNETES_SERVICE_PORT_HTTPS || 443,
      path,
      ca,
      headers: { Authorization: `Bearer ${token}` },
      timeout: 10000,
    }, (response) => {
      let body = '';
      response.setEncoding('utf8');
      response.on('data', (chunk) => { body += chunk; });
      response.on('error', reject);
      response.on('end', () => {
        if (response.statusCode !== 200) {
          reject(new Error(`Kubernetes API ${path} returned HTTP ${response.statusCode}`));
          return;
        }
        try {
          resolve(JSON.parse(body));
        } catch (error) {
          reject(error);
        }
      });
    });
    request.on('timeout', () => request.destroy(new Error('Kubernetes API request timed out')));
    request.on('error', reject);
  });
}

async function collectAndPublish({ clusterName, namespace, deploymentName, get, publish }) {
  const [nodes, workload] = await Promise.all([
    get('/api/v1/nodes'),
    get(`/apis/apps/v1/namespaces/${encodeURIComponent(namespace)}/deployments/${encodeURIComponent(deploymentName)}`),
  ]);
  if (!Array.isArray(nodes.items)) throw new Error('Kubernetes node list is invalid');
  await publish({
    Namespace: 'MultiRegionDR/ClusterReadiness',
    MetricData: [
      { MetricName: 'NodesReady', Value: nodeReadiness(nodes.items) ? 1 : 0, Unit: 'Count', Dimensions: [{ Name: 'ClusterName', Value: clusterName }] },
      { MetricName: 'DeploymentReady', Value: deploymentReadiness(workload) ? 1 : 0, Unit: 'Count', Dimensions: [{ Name: 'ClusterName', Value: clusterName }] },
    ],
  });
}

async function checkImage({ repositoryName, digest, describe, publish }) {
  if (!repositoryName || !/^sha256:[0-9a-f]{64}$/.test(digest || '')) {
    throw new Error('Image readiness requires a repository name and valid immutable digest');
  }
  let available = false;
  try {
    const result = await describe({ repositoryName, imageIds: [{ imageDigest: digest }] });
    available = result.imageDetails?.length === 1 && result.imageDetails[0].imageDigest === digest;
  } catch (error) {
    console.error('Recovery image lookup failed:', error.message);
  }
  await publish({
    Namespace: 'MultiRegionDR/ImageReadiness',
    MetricData: [{ MetricName: 'ImageAvailable', Value: available ? 1 : 0, Unit: 'Count', Dimensions: [{ Name: 'Repository', Value: repositoryName }, { Name: 'Verifier', Value: 'Kubernetes' }] }],
  });
  if (!available) throw new Error('Promoted image could not be verified in recovery ECR');
}

async function main() {
  const { CLUSTER_NAME, DEPLOYMENT_NAME, DEPLOYMENT_NAMESPACE, AWS_REGION } = process.env;
  if (!CLUSTER_NAME || !DEPLOYMENT_NAME || !DEPLOYMENT_NAMESPACE || !AWS_REGION || !process.env.KUBERNETES_SERVICE_HOST) {
    throw new Error('Cluster, deployment, namespace, AWS region, and Kubernetes service host are required');
  }
  const serviceAccount = '/var/run/secrets/kubernetes.io/serviceaccount';
  const token = fs.readFileSync(`${serviceAccount}/token`, 'utf8');
  const ca = fs.readFileSync(`${serviceAccount}/ca.crt`);
  const client = new CloudWatchClient({ region: AWS_REGION });
  await collectAndPublish({
    clusterName: CLUSTER_NAME,
    namespace: DEPLOYMENT_NAMESPACE,
    deploymentName: DEPLOYMENT_NAME,
    get: (path) => requestKubernetes(path, token, ca),
    publish: (data) => client.send(new PutMetricDataCommand(data)),
  });
  if (process.env.CHECK_RECOVERY_IMAGE === 'true') {
    const ecr = new ECRClient({ region: AWS_REGION });
    await checkImage({
      repositoryName: process.env.IMAGE_REPOSITORY_NAME,
      digest: process.env.IMAGE_DIGEST,
      describe: (input) => ecr.send(new DescribeImagesCommand(input)),
      publish: (data) => client.send(new PutMetricDataCommand(data)),
    });
  }
  console.log('Published Kubernetes readiness metrics');
}

if (require.main === module) {
  main().catch((error) => {
    console.error('Kubernetes readiness verification failed:', error.message);
    process.exitCode = 1;
  });
}

module.exports = { nodeReadiness, deploymentReadiness, collectAndPublish, checkImage };
