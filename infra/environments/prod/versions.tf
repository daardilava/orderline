terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      # Pinned to 5.80.x: newer 5.x versions wait for a lifecycle field that
      # LocalStack 3.8 does not return, so bucket expiry rules never finish.
      # Revisit when LocalStack is upgraded.
      version = "~> 5.80.0"
    }
  }

  # Practice setup: state is kept locally and ignored by git.
  # A real environment keeps state in an S3 bucket with locking, so two
  # engineers cannot apply at the same time. See docs/environments.md.
  backend "local" {}
}
