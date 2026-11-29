# iam-cluster-roles

Creates the two IAM roles required before an EKS cluster can be provisioned:

- `eks_cluster` role — assumed by the EKS control plane (`AmazonEKSClusterPolicy`).
- `eks_node` role — assumed by worker node EC2 instances (`AmazonEKSWorkerNodePolicy`, `AmazonEKS_CNI_Policy`, `AmazonEC2ContainerRegistryReadOnly`).

IAM roles for IRSA (IAM Roles for Service Accounts), which require the cluster's OIDC issuer URL to exist first, are created alongside the EKS cluster module in Stage 4 rather than here.

## Inputs / Outputs

See [variables.tf](variables.tf) and [outputs.tf](outputs.tf).
