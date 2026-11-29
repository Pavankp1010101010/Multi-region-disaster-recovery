# Infrastructure (Terraform)

Terraform code for the regional foundations of this project: networking (VPC/subnets/NAT), IAM roles required for EKS, and the remote state backend. EKS clusters themselves, the database, and application-level resources are added in later stages and layered on top of this foundation.

## Layout

```text
infrastructure/
├── bootstrap/
│   └── state-backend/     # Creates the S3 bucket used for remote state. Apply this first, once.
├── modules/
│   ├── networking/         # Reusable VPC/subnet/NAT module, used by both environments
│   └── iam-cluster-roles/  # Reusable EKS cluster/node IAM role module
└── environments/
    ├── primary/             # Primary region root module (networking + IAM)
    └── recovery/            # Recovery region root module (networking + IAM)
```

## First-time setup (per AWS account)

1. **Bootstrap the state backend** (once):

   ```powershell
   cd infrastructure/bootstrap/state-backend
   cp terraform.tfvars.example terraform.tfvars   # edit for your account/region
   terraform init
   terraform plan
   terraform apply
   ```

   Note the `state_bucket_name` output.

2. **Initialize and apply each environment**, supplying the bucket name from step 1:

   ```powershell
   cd infrastructure/environments/primary
   cp terraform.tfvars.example terraform.tfvars        # edit for your account/region
   cp backend.hcl.example backend.hcl                   # fill in bucket (and region/key if changed)
   terraform init -backend-config=backend.hcl
   terraform plan
   terraform apply
   ```

   Repeat for `infrastructure/environments/recovery`.

Every `*.tfvars`, `backend.hcl`, and `.terraform/` directory is gitignored — only the `.example` templates are committed, so this project stays generic and safe to fork into any AWS account.

## Validating without applying anything

Safe to run at any time, with no AWS credentials or cost:

```powershell
terraform fmt -recursive -check
cd infrastructure/environments/primary   # or recovery, or bootstrap/state-backend
terraform init -backend=false
terraform validate
```

Security scanning (also safe, no credentials required):

```powershell
trivy config infrastructure/
```

## Design notes

- Both environments use the same reusable `networking` and `iam-cluster-roles` modules, parameterized by region, CIDR, and environment name — see [docs/decisions/0004-terraform-state-management.md](../docs/decisions/0004-terraform-state-management.md) for the state design rationale.
- Each environment keeps **separate Terraform state** (distinct S3 object keys), so a problem with one environment cannot block operations on the other.
- A single NAT gateway per environment is used by default to control cost; see [modules/networking/README.md](modules/networking/README.md) for the trade-off and how to change it.
- No account ID, bucket name, or other account-specific value is committed anywhere in this directory.

## Accepted security scan findings

A `trivy config` scan of this directory is clean at HIGH/CRITICAL severity. One LOW-severity finding is knowingly accepted rather than fixed:

- **AWS-0089 (LOW) — Terraform state S3 bucket does not have access logging enabled.** Enabling it would require a second, dedicated logging-destination bucket, adding cost and complexity disproportionate to the risk for this bucket (which only ever holds Terraform state objects, is already private, versioned, and encrypted with a customer-managed KMS key). Revisit if this project's state bucket ever holds more sensitive content.
