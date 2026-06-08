variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "zone" {
  type = string
}

variable "subnet_name" {
  type        = string
  description = "Subnet for the compute instance"
}

variable "network_name" {
  type        = string
  description = "VPC network name"
}
