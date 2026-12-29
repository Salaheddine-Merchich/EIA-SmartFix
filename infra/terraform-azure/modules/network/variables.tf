variable "project" {
  type = string
}

variable "environment" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "vnet_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.20.1.0/24"
}

variable "allowed_ssh_cidr" {
  type = string
}

variable "allowed_k8s_api_cidr" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
