# GitOps — Argo CD Desired State

`Application` manifests defining what each cluster should run, pulled directly from this repository. Each cluster runs its own Argo CD instance (installed per [platform/README.md](../README.md)) and manages its own `Application`, pointed at this same repo/chart with its own values file — so the exact same chart definition can run in either region, configured differently (per [docs/decisions/0001-warm-standby.md](../../docs/decisions/0001-warm-standby.md)).

| File | Applies to | Values file used |
|---|---|---|
| [application-primary.yaml](application-primary.yaml) | Primary cluster's Argo CD | `values-primary.yaml` |
| [application-recovery.yaml](application-recovery.yaml) | Recovery cluster's Argo CD | `values-recovery.yaml` |

## Apply

```powershell
# Edit the image.repository parameter in each file first, or override at apply time with --set.
kubectl --context primary apply -f application-primary.yaml
kubectl --context recovery apply -f application-recovery.yaml
```

Argo CD then continuously syncs each cluster to match this repository's `main` branch (`automated: { prune: true, selfHeal: true }`) — a manual cluster change is reverted on the next sync, and deleting a resource from the chart prunes it from the cluster.

## Verifying

```powershell
kubectl --context primary -n argocd get applications
argocd app get dr-demo-app   # if the argocd CLI is installed and logged in
```
