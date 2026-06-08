variable "gke_target_cluster_name" {
  type        = string
  description = "TODO: name of your target GKE cluster"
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
