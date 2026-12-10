variable "environment" {
  description = "Environment name, for example test or prod."
  type        = string
}

variable "queue_name" {
  description = "Name of the job queue. Production keeps the name it was created with by hand."
  type        = string
}

variable "bucket_name" {
  description = "Name of the export bucket. Production keeps the name it was created with by hand."
  type        = string
}

variable "queue_visibility_timeout_seconds" {
  description = "How long a received job stays hidden from other workers. Must be longer than the slowest job."
  type        = number
}

variable "max_receive_count" {
  description = "Attempts before a failing job is moved to the dead-letter queue."
  type        = number
  default     = 5
}

variable "export_retention_days" {
  description = "Days an export file is kept before it is deleted."
  type        = number
}

variable "secret_recovery_window_days" {
  description = "Days a deleted secret can still be restored. 0 deletes immediately."
  type        = number
}
