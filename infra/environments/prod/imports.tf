# Adopt the resources that were created by hand, so Terraform manages them
# without deleting and recreating them (which would lose queued jobs and exports).
#
# Run `terraform plan` first: it must say "import" for these two resources,
# never "destroy" or "replace". Once imported, these blocks can stay; they do
# nothing for resources already in the state.

variable "existing_queue_url" {
  description = "URL of the queue created by hand. SQS resources are imported by URL."
  type        = string
  default     = "http://localhost:4566/000000000000/orderline-jobs"
}

import {
  to = module.app.aws_sqs_queue.jobs
  id = var.existing_queue_url
}

import {
  to = module.app.aws_s3_bucket.exports
  id = "orderline-exports"
}
