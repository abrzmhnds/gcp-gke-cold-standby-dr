output "cluster_name" {
  value = module.target.cluster_name
}

output "cluster_endpoint" {
  value = module.target.cluster_endpoint
}

output "cluster_ca_certificate" {
  value     = module.target.cluster_ca_certificate
  sensitive = true
}
