module "gke" {
  source  = "terraform-google-modules/kubernetes-engine/google//modules/private-cluster"
  version = "~> 35.0"

  project_id        = var.project_id
  name              = var.cluster_name
  regional          = false
  zones             = [var.zone]
  network           = var.network_name
  subnetwork        = var.gke_source_subnet_name
  ip_range_pods     = var.gke_source_pods_range_name
  ip_range_services = var.gke_source_services_range_name

  identity_namespace = "${var.project_id}.svc.id.goog"

  gke_backup_agent_config = true

  # Private cluster
  enable_private_nodes    = true
  enable_private_endpoint = true
  # master_ipv4_cidr_block = "10.2.0.32/28"

  # Authorized networks
  master_authorized_networks = [
    {
      cidr_block   = "10.1.0.0/24"
      display_name = "computerange"
    },
  ]

  node_pools = [
    {
      autoscaling  = false
      name         = "default-pool"
      machine_type = "n2-standard-2"
      min_count    = 1
      max_count    = 2
      disk_size_gb = 50
      disk_type    = "pd-balanced"
      auto_repair  = true
      auto_upgrade = true
      spot         = true
    },
  ]

  remove_default_node_pool = true
  deletion_protection      = false
}
