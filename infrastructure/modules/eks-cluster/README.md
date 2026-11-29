# eks-cluster

Provisions an EKS cluster and a managed node group, plus the IRSA (IAM Roles for Service Accounts) plumbing needed by cluster add-ons:

- EKS cluster with control plane logging enabled (api, audit, authenticator, controllerManager, scheduler) to a retention-bounded CloudWatch Logs group.
- Public API endpoint access is restricted via `cluster_public_access_cidrs`, which deliberately defaults to a non-functional placeholder (`127.0.0.1/32`) rather than `0.0.0.0/0` — set it to your own IP/CIDR before applying, or set `endpoint_public_access = false` and use a VPN/bastion/Session Manager instead.
- A managed node group in the private subnets.
- Default add-ons (vpc-cni, kube-proxy, coredns) managed explicitly for version visibility.
- An IAM OIDC provider for the cluster (required for IRSA).
- An IRSA role pre-created for the AWS Load Balancer Controller, which is installed via Helm (not Terraform) alongside the application in this stage — see [platform/kubernetes/](../../../platform/kubernetes/).

## Why the cluster/node IAM roles aren't created here

Those are created by the [iam-cluster-roles](../iam-cluster-roles/README.md) module in Stage 3, since they're a prerequisite the EKS cluster resource itself depends on. This module only creates roles that require the cluster to exist first (the OIDC-issuer-dependent IRSA role).

## Cost

An EKS cluster's control plane has a fixed hourly cost regardless of node count (check current AWS pricing for your region). Each worker node is billed as a normal EC2 instance. See the root [infrastructure/README.md](../../README.md) for a full cost breakdown including this module.

## Inputs / Outputs

See [variables.tf](variables.tf) and [outputs.tf](outputs.tf).
