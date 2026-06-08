variable "compute_subnet_name" {
  type        = string
  description = "TODO: name of your pre-created subnet for the bastion compute instance"
}

variable "gke_source_cluster_name" {
  type        = string
  description = "TODO: name of your source GKE cluster"
}

variable "gke_target_cluster_name" {
  type        = string
  description = "TODO: name of your target GKE cluster, used by the packaged target stack"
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
