variable "project_id" {
  type        = string
  description = "Google Cloud project ID"
  default     = "your-gcp-project-id"
}

variable "region" {
  type        = string
  description = "Region for the Cloud Run restore trigger"
  default     = "your-source-region"
}

variable "artifact_bucket_name" {
  type        = string
  description = "Bucket that stores the manually uploaded Terraform artifact"
  default     = "your-dr-artifact-bucket"
}

variable "artifact_bucket_location" {
  type        = string
  description = "Location for the DR artifact bucket"
  default     = "ASIA-SOUTHEAST2"
}

variable "artifact_object_name" {
  type        = string
  description = "Object path for the target Terraform artifact"
  default     = "gke-target/latest.tar.gz"
}

variable "terraform_state_bucket_name" {
  type        = string
  description = "Bucket that stores Terraform state"
  default     = "your-terraform-state-bucket"
}

variable "cloud_run_image" {
  type        = string
  description = "Container image for the Cloud Run restore trigger service"
}

variable "cloud_run_invoker_members" {
  type        = list(string)
  description = "IAM members allowed to invoke the restore trigger service"
  default     = []
}

variable "cloud_build_project_roles" {
  type        = list(string)
  description = "TODO: roles or custom roles granted to the Cloud Build restore service account"
  default = [
    "roles/iam.serviceAccountUser",
    "roles/logging.logWriter",
    "roles/serviceusage.serviceUsageConsumer",
    "roles/gkebackup.editor",
  ]
}

variable "backup_location" {
  type        = string
  description = "Backup for GKE backup location"
  default     = "your-source-region"
}

variable "backup_plan" {
  type        = string
  description = "Backup for GKE backup plan name"
  default     = "your-backup-plan"
}

variable "restore_location" {
  type        = string
  description = "Backup for GKE restore location"
  default     = "your-target-region"
}

variable "restore_plan" {
  type        = string
  description = "Backup for GKE restore plan name"
  default     = "your-restore-plan"
}

variable "target_location" {
  type        = string
  description = "Target GKE cluster zone or region"
  default     = "your-target-zone"
}

variable "target_cluster" {
  type        = string
  description = "Target GKE cluster name"
  default     = "your-target-gke-cluster"
}

variable "target_terraform_dir" {
  type        = string
  description = "Terraform directory inside the extracted artifact"
  default     = "stacks/gke-target"
}
