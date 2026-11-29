terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Intentionally local state: this configuration creates the remote backend
  # itself, so it cannot depend on that backend existing yet (the classic
  # bootstrap chicken-and-egg problem). See README.md for the documented
  # state-recovery approach for this specific root module.
}
