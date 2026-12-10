# Test environment. Created from scratch by Terraform.
# Differences from production are intentional and listed in docs/environments.md.

module "app" {
  source = "../../modules/app-environment"

  environment                      = "test"
  queue_name                       = "orderline-test-jobs"
  bucket_name                      = "orderline-test-exports"
  queue_visibility_timeout_seconds = 120 # same as production: test must show the same retry timing
  export_retention_days            = 7   # test exports are throwaway
  secret_recovery_window_days      = 0   # test secrets can be deleted at once
}

output "queue_url" { value = module.app.queue_url }
output "dead_letter_queue_url" { value = module.app.dead_letter_queue_url }
output "export_bucket" { value = module.app.export_bucket }
output "database_url_secret_name" { value = module.app.database_url_secret_name }
