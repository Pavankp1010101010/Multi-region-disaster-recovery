# Platform — Kubernetes and GitOps

This directory holds everything needed to run the demo application on the EKS clusters provisioned in [infrastructure/](../../infrastructure/README.md):

```text
platform/
├── kubernetes/
│   └── dr-demo-app/        # Helm chart for the demo application
└── gitops/                 # Argo CD Application manifests (desired state)
```

## Install order (per cluster)

Both the primary and recovery clusters are set up identically; repeat these steps once per cluster (`--kube-context primary` / `--kube-context recovery`).

### 1. AWS Load Balancer Controller

Required so the application's Ingress resources provision a real ALB. Uses the IRSA role Terraform already created (`eks_lb_controller_role_arn` output).

```powershell
helm repo add eks https://aws.github.io/eks-charts
helm repo update

helm install aws-load-balancer-controller eks/aws-load-balancer-controller `
  -n kube-system `
  --kube-context <primary|recovery> `
  --set clusterName=<eks_cluster_name output> `
  --set region=<aws_region> `
  --set vpcId=<vpc_id output> `
  --set serviceAccount.create=true `
  --set serviceAccount.name=aws-load-balancer-controller `
  --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"=<eks_lb_controller_role_arn output>
```

Verify: `kubectl --context <primary|recovery> -n kube-system get pods -l app.kubernetes.io/name=aws-load-balancer-controller`

### 2. Argo CD

```powershell
kubectl --context <primary|recovery> create namespace argocd
kubectl --context <primary|recovery> apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

Verify: `kubectl --context <primary|recovery> -n argocd get pods`

### 3. Connecting the app to RDS

Both environments' Helm values point at RDS (`bundledPostgres.enabled: false`, `externalDatabase.secretName: dr-demo-db-credentials`). The following records the original setup, not a complete or safe recovery procedure. Do not pass passwords in command-line arguments or commit secret values. The recovery secret omits the password, so rebuilding the Kubernetes Secret during a primary-region outage currently depends on primary-region credentials. A recovery-local credential mechanism and safe provisioning procedure remain to be implemented and verified:

```powershell
# Primary cluster: has its own full connection details including password.
$secret = aws secretsmanager get-secret-value --secret-id <primary db_secret_arn output> --region <primary-region> --query SecretString --output text | ConvertFrom-Json
kubectl --context primary create secret generic dr-demo-db-credentials `
  --from-literal=host=$($secret.host) `
  --from-literal=port=$($secret.port) `
  --from-literal=database=$($secret.database) `
  --from-literal=username=$($secret.username) `
  --from-literal=password=$($secret.password)

# Recovery cluster: its own secret has no password (a read replica shares the
# primary's master credentials) — reuse the primary's password with the
# replica's own host/port.
$replicaSecret = aws secretsmanager get-secret-value --secret-id <recovery db_secret_arn output> --region <recovery-region> --query SecretString --output text | ConvertFrom-Json
kubectl --context recovery create secret generic dr-demo-db-credentials `
  --from-literal=host=$($replicaSecret.host) `
  --from-literal=port=$($replicaSecret.port) `
  --from-literal=database=$($replicaSecret.database) `
  --from-literal=username=$($replicaSecret.username) `
  --from-literal=password=$($secret.password)
```

### 4. Connecting the app to S3 (optional object storage)

Set `s3.bucketName`, `s3.region`, and `s3.appAccessRoleArn` in each environment's values file (or override at apply time) from that environment's `s3_bucket_name`/`s3_app_access_role_arn` Terraform outputs. No Kubernetes Secret is needed here — the application authenticates to S3 purely via IRSA (the service account's annotated IAM role), never static credentials. If left unset, `/api/files` responds `503` rather than erroring.

### 5. Deploy the application via Argo CD

Apply the `Application` manifest for this cluster from [platform/gitops/](../gitops/README.md) — Argo CD then pulls the Helm chart from this repository and keeps the cluster in sync automatically.

## Why Helm *and* Argo CD

- The [dr-demo-app Helm chart](kubernetes/dr-demo-app/README.md) defines *how* the application is packaged and configured (probes, resources, rollout strategy, ALB ingress, database wiring).
- Argo CD defines *that* a given cluster should run a given chart version/values, continuously reconciling the live cluster against what's committed to this repository — the GitOps desired-state layer.

## A note on Helm's `lookup` function and Argo CD

Argo CD renders Helm charts without a live cluster connection by default, so `lookup()` always returns empty during a GitOps sync. The bundled-Postgres password in this chart is therefore **deterministically derived**, not looked up or randomly generated, specifically so it renders identically whether installed with plain `helm install` or synced by Argo CD. See the comment in [templates/secret-postgres.yaml](kubernetes/dr-demo-app/templates/secret-postgres.yaml).

## Accepted security scan findings

A `trivy config` scan of `platform/` is clean except for three knowingly accepted findings, all specific to the temporary bundled-Postgres component (never the application container itself):

- **KSV-0012 / KSV-0014 (MEDIUM/HIGH) — bundled Postgres container doesn't set `runAsNonRoot`/`readOnlyRootFilesystem`.** The official `postgres:alpine` image's entrypoint must start as root to fix up data-directory ownership before dropping privileges internally, and needs a writable root filesystem for that same reason. Accepted only for this explicitly temporary, non-persistent bridge database (see [kubernetes/dr-demo-app/README.md](kubernetes/dr-demo-app/README.md)) — the application container itself (`dr-demo-app`) runs fully hardened (non-root, read-only root filesystem, all capabilities dropped, no privilege escalation).
- **KSV-01010 (MEDIUM) — ConfigMap key `HEARTBEAT_INTERVAL_MS` flagged as "sensitive content."** False positive: this is a plain integer (the heartbeat interval in milliseconds), not a secret.
