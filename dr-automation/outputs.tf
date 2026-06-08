output "restore_trigger_url" {
  value = google_cloud_run_v2_service.restore_trigger.uri
}

output "cloud_run_service_account" {
  value = google_service_account.cloud_run.email
}

output "cloud_build_service_account" {
  value = google_service_account.cloud_build.email
}

output "artifact_uri" {
  value = local.artifact_uri
}
