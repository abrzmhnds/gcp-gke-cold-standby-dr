variable "project_id" {
  type = string
}

variable "cluster_name" {
  type        = string
  description = "TODO: name of your target GKE cluster"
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

variable "gke_sg_subnet_name" {
  type        = string
  description = "TODO: name of your pre-created subnet for the target GKE cluster"
}

variable "gke_sg_pods_range_name" {
  type        = string
  description = "Name of the secondary range used for target GKE pod IPs"
}

variable "gke_sg_services_range_name" {
  type        = string
  description = "Name of the secondary range used for target GKE service IPs"
}
