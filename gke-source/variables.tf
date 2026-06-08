variable "project_id" {
  type = string
}

variable "cluster_name" {
  type        = string
  description = "TODO: name of your source GKE cluster"
}

variable "region" {
  type = string
}

variable "zone" {
  type = string
}

variable "network_name" {
  type        = string
  description = "TODO: name of your VPC network"
}

variable "gke_source_subnet_name" {
  type        = string
  description = "TODO: name of your pre-created subnet for the source GKE cluster"
}

variable "gke_source_pods_range_name" {
  type        = string
  description = "Name of the secondary range used for source GKE pod IPs"
}

variable "gke_source_services_range_name" {
  type        = string
  description = "Name of the secondary range used for source GKE service IPs"
}
