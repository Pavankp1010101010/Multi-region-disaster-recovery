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

Both environments' Helm values point at RDS (`bundledPostgres.enabled: false`, `externalDatabase.secretName: dr-demo-db-credentials`). Never commit secret values or pass passwords in command-line arguments.

With an authorized AWS identity and Kubernetes context, create the primary
Secret directly from its regional Secrets Manager connection secret:

```powershell
.\platform\scripts\create-primary-db-secret.ps1 `
  -Region <primary-region> `
  -Context <primary-context> `
  -ConnectionSecretName <primary-connection-secret-name>
```

The script sends Secret values to Kubernetes over stdin instead of passing
them as arguments or writing a file. It refuses to overwrite an existing
Secret; replacement and rollout require a separately reviewed procedure.
The script is implemented but has not yet been exercised in this project.

For an isolated database exercise, [values-rehearsal.yaml](kubernetes/dr-demo-app/values-rehearsal.yaml) defines a separate, private Helm fixture: no ingress, S3 access, automatic migrations, seed writes, or heartbeat worker. The [rehearsal runbook](../docs/runbooks/isolated-recovery.md) describes the separate Secret and observation helpers. Deploy in its own namespace rather than changing the Argo-managed applications. The complete procedure remains unverified; exposing it publicly or switching live traffic requires additional controls and review.

For recovery, first configure `db_secret_replica_region` in the primary Terraform environment and verify the replica is `InSync`. The replicated primary connection secret contains the password **and primary endpoint**; the separate recovery connection secret supplies the recovery endpoint. With an authorized AWS identity and Kubernetes context, create a new recovery Secret using only recovery-region Secrets Manager calls:

```powershell
.\platform\scripts\create-recovery-db-secret.ps1 `
  -RecoveryRegion <recovery-region> `
  -RecoveryContext <recovery-context> `
  -PrimarySecretName <primary-connection-secret-name> `
  -RecoverySecretName <recovery-connection-secret-name>
```

The script sends the Secret to Kubernetes over stdin instead of passing its values in arguments or writing a file. It fails if the Kubernetes Secret already exists rather than replacing it. When rebuilding an existing Secret, follow a reviewed operational procedure to replace it and restart affected pods. Kubernetes Secret access and encryption at rest must be restricted appropriately. Secret replication adds cost, depends on recovery-region KMS and IAM access, and does not guarantee that the latest credential change has replicated at the time of a disaster.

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
