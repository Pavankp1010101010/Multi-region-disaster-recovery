terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Partial backend configuration: real values (bucket, key, region) are
  # supplied at `terraform init` time via -backend-config, so this file
  # stays generic and reusable across readers' own AWS accounts.
  # See backend.hcl.example for the expected format.
  backend "s3" {}
}
