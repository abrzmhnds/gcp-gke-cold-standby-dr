provider "google" {
  project = local.project_id
  region  = local.region
  zone    = local.zone
}

terraform {
  required_version = ">= 1.10.0"
  backend "gcs" {
    # TODO: replace with your own GCS bucket for Terraform state.
    bucket = "your-terraform-state-bucket"
    prefix = "gke-failover/gke-target/"
  }
}

locals {
  # TODO: replace with your own target project, region, zone, and VPC.
  project_id   = "your-gcp-project-id"
  region       = "your-target-region"
  zone         = "your-target-zone"
  network_name = "your-vpc-name"
}

module "target" {
  source = "../../gke-target"

  project_id                 = local.project_id
  cluster_name               = var.gke_target_cluster_name
  region                     = local.region
  zone                       = local.zone
  network_name               = local.network_name
  gke_sg_subnet_name         = var.gke_sg_subnet_name
  gke_sg_pods_range_name     = var.gke_sg_pods_range_name
  gke_sg_services_range_name = var.gke_sg_services_range_name
}
