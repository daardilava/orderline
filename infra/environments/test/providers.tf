variable "aws_endpoint_url" {
  description = "Set to the LocalStack URL for local practice; null for real AWS."
  type        = string
  default     = "http://localhost:4566"
}

locals {
  emulated = var.aws_endpoint_url != null
}

provider "aws" {
  region = "eu-central-1" # Frankfurt

  # Only used against the local emulator. Real AWS uses the operator's own credentials.
  access_key                  = local.emulated ? "test" : null
  secret_key                  = local.emulated ? "test" : null
  skip_credentials_validation = local.emulated
  skip_requesting_account_id  = local.emulated
  skip_metadata_api_check     = local.emulated
  s3_use_path_style           = local.emulated

  dynamic "endpoints" {
    for_each = local.emulated ? [var.aws_endpoint_url] : []
    content {
      iam            = endpoints.value
      s3             = endpoints.value
      secretsmanager = endpoints.value
      sqs            = endpoints.value
      sts            = endpoints.value
    }
  }
}
