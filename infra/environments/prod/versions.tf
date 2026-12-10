terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  # Practice setup: state is kept locally and ignored by git.
  # A real environment keeps state in an S3 bucket with locking, so two
  # engineers cannot apply at the same time. See docs/environments.md.
  backend "local" {}
}
