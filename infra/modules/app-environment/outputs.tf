output "queue_url" {
  description = "QUEUE_URL for the API and the worker."
  value       = aws_sqs_queue.jobs.url
}

output "dead_letter_queue_url" {
  description = "Where jobs go after failing max_receive_count times."
  value       = aws_sqs_queue.jobs_dead_letter.url
}

output "export_bucket" {
  description = "EXPORT_BUCKET for the worker."
  value       = aws_s3_bucket.exports.bucket
}

output "database_url_secret_name" {
  description = "Name of the secret that holds DATABASE_URL. The value is not managed here."
  value       = aws_secretsmanager_secret.database_url.name
}

output "api_policy_arn" {
  value = aws_iam_policy.api.arn
}

output "worker_policy_arn" {
  value = aws_iam_policy.worker.arn
}
