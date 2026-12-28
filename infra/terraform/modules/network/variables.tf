variable "project" {
  description = "Project identifier"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet"
  type        = string
}

variable "private_subnet_cidr" {
  description = "CIDR block for the private subnet"
  type        = string
}

variable "availability_zone" {
  description = "Availability zone for primary subnet"
  type        = string
}

variable "allowed_ssh_cidr" {
  description = "CIDR allowed to SSH into cluster nodes"
  type        = string
}

variable "allowed_k8s_api_cidr" {
  description = "CIDR allowed to reach Kubernetes API (6443)"
  type        = string
}
