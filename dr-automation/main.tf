provider "google" {
  project = var.project_id
  region  = var.region
}

terraform {
  required_version = ">= 1.10.0"
  backend "gcs" {
    # TODO: replace with your own GCS bucket for Terraform state.
    bucket = "your-terraform-state-bucket"
    prefix = "gke-failover/dr-automation/"
  }
}

locals {
  artifact_uri = "gs://${var.artifact_bucket_name}/${var.artifact_object_name}"
}

resource "google_project_service" "required" {
  for_each = toset([
    "cloudbuild.googleapis.com",
    "run.googleapis.com",
    "artifactregistry.googleapis.com",
    "iam.googleapis.com",
    "gkebackup.googleapis.com",
    "container.googleapis.com",
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_storage_bucket" "dr_artifacts" {
  name                        = var.artifact_bucket_name
  location                    = var.artifact_bucket_location
  uniform_bucket_level_access = true

  versioning {
    enabled = true
  }
}

resource "google_service_account" "cloud_run" {
  account_id   = "gke-restore-trigger-sa"
  display_name = "GKE restore trigger Cloud Run service account"
}

resource "google_service_account" "cloud_build" {
  account_id   = "gke-dr-cloudbuild-sa"
  display_name = "GKE DR restore Cloud Build service account"
}

resource "google_project_iam_member" "cloud_run_build_editor" {
  project = var.project_id
  role    = "roles/cloudbuild.builds.editor"
  member  = "serviceAccount:${google_service_account.cloud_run.email}"
}

resource "google_service_account_iam_member" "cloud_run_can_use_cloud_build_sa" {
  service_account_id = google_service_account.cloud_build.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.cloud_run.email}"
}

resource "google_storage_bucket_iam_member" "cloud_build_artifact_reader" {
  bucket = google_storage_bucket.dr_artifacts.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.cloud_build.email}"
}

resource "google_storage_bucket_iam_member" "cloud_build_state_writer" {
  bucket = var.terraform_state_bucket_name
  role   = "roles/storage.objectUser"
  member = "serviceAccount:${google_service_account.cloud_build.email}"
}

resource "google_project_iam_member" "cloud_build_project_roles" {
  for_each = toset(var.cloud_build_project_roles)

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.cloud_build.email}"
}

resource "google_cloud_run_v2_service" "restore_trigger" {
  name                = "gke-restore-trigger"
  location            = var.region
  deletion_protection = false
  ingress             = "INGRESS_TRAFFIC_ALL"

  template {
    service_account = google_service_account.cloud_run.email
    timeout         = "300s"

    containers {
      image = var.cloud_run_image

      ports {
        container_port = 8080
      }

      env {
        name  = "PROJECT_ID"
        value = var.project_id
      }

      env {
        name  = "ARTIFACT_URI"
        value = local.artifact_uri
      }

      env {
        name  = "BACKUP_LOCATION"
        value = var.backup_location
      }

      env {
        name  = "BACKUP_PLAN"
        value = var.backup_plan
      }

      env {
        name  = "RESTORE_LOCATION"
        value = var.restore_location
      }

      env {
        name  = "RESTORE_PLAN"
        value = var.restore_plan
      }

      env {
        name  = "TARGET_LOCATION"
        value = var.target_location
      }

      env {
        name  = "TARGET_CLUSTER"
        value = var.target_cluster
      }

      env {
        name  = "TARGET_TERRAFORM_DIR"
        value = var.target_terraform_dir
      }

      env {
        name  = "CLOUD_BUILD_SERVICE_ACCOUNT"
        value = google_service_account.cloud_build.id
      }
    }
  }

  depends_on = [google_project_service.required]
}

resource "google_cloud_run_v2_service_iam_member" "invokers" {
  for_each = toset(var.cloud_run_invoker_members)

  project  = var.project_id
  location = google_cloud_run_v2_service.restore_trigger.location
  name     = google_cloud_run_v2_service.restore_trigger.name
  role     = "roles/run.invoker"
  member   = each.value
}
