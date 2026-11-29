# Terraform State Backend Bootstrap

Creates the single S3 bucket used to store Terraform remote state for every environment in this project (primary, recovery, and any shared/global configuration), each under its own object key.

This is applied **once**, before any other Terraform configuration in this repository, and only re-applied if the backend itself needs to change.

## Why this is separate from everything else

Every other Terraform root module in this repository (`infrastructure/environments/*`) configures a remote `s3` backend. That backend has to point at a bucket that already exists — it cannot create its own storage. This bootstrap configuration solves that by using **local state** (intentionally, and only here) to create the bucket once.

## Usage

```powershell
cd infrastructure/bootstrap/state-backend
cp terraform.tfvars.example terraform.tfvars   # edit values for your own account/region
terraform init
terraform plan
terraform apply
```

Record the `state_bucket_name` output — it is required (via `-backend-config`) by every environment in `infrastructure/environments/`. See [backend.hcl.example](../../environments/primary/backend.hcl.example) for the expected format.

## State recovery for this bootstrap module itself

This is the one piece of infrastructure whose own Terraform state is **not** remote (by necessity). If this local state file is lost:

1. The S3 bucket itself still exists in AWS and still holds every other environment's state (bucket versioning protects against accidental object overwrites/deletes).
2. Recreate a local working directory, run `terraform init`, and use `terraform import aws_s3_bucket.terraform_state <bucket-name>` (and the equivalent `terraform import` commands for the versioning/encryption/public-access-block resources) to reattach this configuration's state to the existing bucket, rather than creating a second, orphaned bucket.
3. Treat the bucket name as important, low-sensitivity operational information worth keeping in your own private notes (this repository does not record it, since it is account-specific).

## Cost

An S3 bucket itself has no fixed hourly cost — you pay only for stored state objects (a few KB each) and request volume, which is negligible for this project's state files.
