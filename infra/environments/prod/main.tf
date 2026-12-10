# Production environment.
# The queue and the bucket already exist: they were created by hand
# (scripts/setup-by-hand.sh). imports.tf adopts them instead of creating new ones.

module "app" {
  source = "../../modules/app-environment"

  environment = "prod"
  queue_name  = "orderline-jobs"    # name chosen by hand; kept so the running app keeps working
  bucket_name = "orderline-exports" # same reason

  # Raised from 30 to 120 in the console during an incident (finding F1):
  # exports took longer than 30 s, so a second worker started the same export.
  # Kept on purpose and now recorded here.
  queue_visibility_timeout_seconds = 120

  export_retention_days       = 90 # logistics may ask for older delivery lists
  secret_recovery_window_days = 7  # a deleted production secret can be restored for a week
}

output "queue_url" { value = module.app.queue_url }
output "dead_letter_queue_url" { value = module.app.dead_letter_queue_url }
output "export_bucket" { value = module.app.export_bucket }
output "database_url_secret_name" { value = module.app.database_url_secret_name }
