# Managed resources of one orderline environment.
#
# This module creates the queue, the export bucket, the secret *reference*
# for the database URL and the access policies for the API and the worker.
# It never contains secret values: the database URL is put into the secret
# by an operator (see docs/runbooks/environment-definitions.md), so it does
# not end up in the repository or in the Terraform state.

locals {
  tags = {
    application = "orderline"
    environment = var.environment
    managed_by  = "terraform"
  }
}

# ---------------------------------------------------------------- queue

resource "aws_sqs_queue" "jobs_dead_letter" {
  name                      = "${var.queue_name}-dead-letter"
  message_retention_seconds = 1209600 # 14 days, time to investigate
  tags                      = local.tags
}

resource "aws_sqs_queue" "jobs" {
  name                       = var.queue_name
  visibility_timeout_seconds = var.queue_visibility_timeout_seconds
  message_retention_seconds  = 345600 # 4 days, the SQS default
  receive_wait_time_seconds  = 10     # long polling, fewer empty receives

  # A job that fails max_receive_count times stops blocking the queue and
  # waits in the dead-letter queue for an engineer.
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.jobs_dead_letter.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = local.tags
}

# ---------------------------------------------------------------- export bucket

resource "aws_s3_bucket" "exports" {
  bucket = var.bucket_name
  tags   = local.tags
}

resource "aws_s3_bucket_public_access_block" "exports" {
  bucket                  = aws_s3_bucket.exports.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "exports" {
  bucket = aws_s3_bucket.exports.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "exports" {
  bucket = aws_s3_bucket.exports.id
  rule {
    id     = "expire-old-exports"
    status = "Enabled"
    filter {
      prefix = "exports/"
    }
    expiration {
      days = var.export_retention_days
    }
  }
}

# ---------------------------------------------------------------- secret reference

resource "aws_secretsmanager_secret" "database_url" {
  name                    = "orderline/${var.environment}/database-url"
  description             = "PostgreSQL connection URL used by the orderline API and worker."
  recovery_window_in_days = var.secret_recovery_window_days
  tags                    = local.tags
}

# ---------------------------------------------------------------- access policies
# Each process gets only what it uses. See docs/access-record.md.

resource "aws_iam_policy" "api" {
  name        = "orderline-${var.environment}-api"
  description = "orderline API: queue jobs, read the database URL."
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "QueueJobs"
        Effect   = "Allow"
        Action   = ["sqs:SendMessage", "sqs:GetQueueUrl"]
        Resource = aws_sqs_queue.jobs.arn
      },
      {
        Sid      = "ReadDatabaseUrl"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = aws_secretsmanager_secret.database_url.arn
      },
    ]
  })
  tags = local.tags
}

resource "aws_iam_policy" "worker" {
  name        = "orderline-${var.environment}-worker"
  description = "orderline worker: process jobs, write exports, read the database URL."
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ProcessJobs"
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:ChangeMessageVisibility",
          "sqs:GetQueueUrl",
        ]
        Resource = aws_sqs_queue.jobs.arn
      },
      {
        Sid      = "WriteExports"
        Effect   = "Allow"
        Action   = ["s3:PutObject"]
        Resource = "${aws_s3_bucket.exports.arn}/exports/*"
      },
      {
        Sid      = "ReadDatabaseUrl"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = aws_secretsmanager_secret.database_url.arn
      },
    ]
  })
  tags = local.tags
}
