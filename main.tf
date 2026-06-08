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
    prefix = "gke-failover/"
  }
}

locals {
  # TODO: replace with your own project, region, zone, and VPC.
  project_id   = "your-gcp-project-id"
  region       = "your-source-region"
  zone         = "your-source-zone"
  network_name = "your-vpc-name"
}

module "gke_source" {
  source = "./gke-source"

  project_id                     = local.project_id
  cluster_name                   = var.gke_source_cluster_name
  region                         = local.region
  zone                           = local.zone
  network_name                   = local.network_name
  gke_source_subnet_name         = var.gke_source_subnet_name
  gke_source_pods_range_name     = var.gke_source_pods_range_name
  gke_source_services_range_name = var.gke_source_services_range_name
}

module "bastion" {
  source = "./bastion"

  project_id   = local.project_id
  region       = local.region
  zone         = local.zone
  subnet_name  = var.compute_subnet_name
  network_name = local.network_name
}
