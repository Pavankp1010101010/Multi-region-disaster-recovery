# GitOps — Argo CD Desired State

`Application` manifests defining what each cluster should run, pulled directly from this repository. Each cluster runs its own Argo CD instance (installed per [platform/README.md](../README.md)) and manages its own `Application`, pointed at this same repo/chart with its own values file — so the exact same chart definition can run in either region, configured differently (per [docs/decisions/0001-warm-standby.md](../../docs/decisions/0001-warm-standby.md)).

| File | Applies to | Values file used |
|---|---|---|
| [application-primary.yaml](application-primary.yaml) | Primary cluster's Argo CD | `values-primary.yaml` |
| [application-recovery.yaml](application-recovery.yaml) | Recovery cluster's Argo CD | `values-recovery.yaml` |

## Apply

Copy each Application manifest to an ignored `*.local.yaml` file. In each copy, change `spec.source.repoURL` to your own fork, set the regional `image.repository` Helm parameter, and add Helm parameters for `s3.bucketName`, `s3.region`, and `s3.appAccessRoleArn` from that environment's Terraform outputs. Keep account-specific overrides local rather than committing them. Apply the local copies:

```powershell
kubectl --context primary apply -f application-primary.local.yaml
kubectl --context recovery apply -f application-recovery.local.yaml
```

Argo CD then continuously syncs each cluster to match this repository's `main` branch (`automated: { prune: true, selfHeal: true }`) — a manual cluster change is reverted on the next sync, and deleting a resource from the chart prunes it from the cluster.

## Automated image releases

Configure these GitHub Actions repository variables after provisioning the primary environment's OIDC publisher role:

| Variable | Value |
|---|---|
| `DR_PUBLISH_ROLE_ARN` | Primary Terraform `github_actions_publisher_role_arn` output |
| `DR_AWS_REGION` | Primary AWS region |
| `DR_RECOVERY_REGION` | Recovery AWS region |
| `DR_ECR_REPOSITORY` | Repository name, not the full registry URL |

For changes to the application, chart, or application workflow on `main`, the release workflow runs integration tests against disposable PostgreSQL, audits dependencies, builds and scans the image, assumes the repository-and-branch-scoped AWS role through OIDC, pushes an immutable uniquely tagged image, and checks for the same digest in the recovery registry. Only after these checks succeed does a separate job commit that digest to the shared Helm values; both Argo CD instances then deploy it automatically. Pull requests run tests and image scanning without publishing. `workflow_dispatch` runs checks without publishing or promotion.

The digest takes precedence over the chart's tag. Replication, registry access, CI permissions, or a concurrent change to application source can prevent promotion; inspect the failed run rather than manually substituting an unverified image. The publishing role cannot modify Git or Kubernetes, and the promotion job cannot assume the AWS role. The release commit uses `GITHUB_TOKEN` and normally does not start another Actions run; the workflow validates the digest before writing it. Configure repository protections appropriate to your environment: direct changes to GitOps files outside this workflow can still cause Argo CD to deploy without these release checks.

The optional **Recovery image readiness** workflow uses the same repository variables to check the currently promoted digest in recovery ECR every 15 minutes. To enable its metric and alarm, configure both Terraform environments as described in [infrastructure/README.md](../../infrastructure/README.md). A failed lookup publishes an unavailable value; failures before metric publication are detected as missing data by the alarm. GitHub schedule delays or outages can therefore alert even when the image exists. This workflow checks image metadata, not a full image pull or application start.

For optional in-cluster readiness monitoring, first publish an application image containing the verifier and enable the Terraform module in each region. Add these Helm parameters to each local Argo CD Application, using the matching environment's `eks_cluster_name`, `aws_region`, and `cluster_readiness_role_arn` Terraform outputs:

```yaml
- name: clusterReadiness.enabled
  value: "true"
- name: clusterReadiness.clusterName
  value: "<cluster-name>"
- name: clusterReadiness.awsRegion
  value: "<region>"
- name: clusterReadiness.roleArn
  value: "<readiness-role-arn>"
```

Apply the local Application and confirm its readiness CronJob publishes both metrics. Match the module's namespace and service account to the Helm release; do not commit local role ARNs. Missing verifier metrics cause the regional alarms to fire.

To use the recovery job for image availability as well, enable
`enable_in_cluster_image_readiness` in recovery Terraform, then add
`clusterReadiness.imageCheck.enabled=true` and
`clusterReadiness.imageCheck.repositoryName=<repository-name>` to the recovery
Application. This requires an immutable digest and gives the verifier read
access to that repository. Its metric has a `Verifier=Kubernetes` dimension,
separate from the GitHub workflow. Confirm publication and alarm recovery.

## Verifying

```powershell
kubectl --context primary -n argocd get applications
argocd app get dr-demo-app   # if the argocd CLI is installed and logged in
```
