variable "aws_region" {
  type    = string
  default = "eu-west-3"
}

variable "project" {
  type    = string
  default = "eia-smartfix"
}

variable "environment" {
  type    = string
  default = "staging"
}

variable "availability_zone" {
  type    = string
  default = "eu-west-3a"
}

variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.20.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.20.2.0/24"
}

variable "allowed_ssh_cidr" {
  description = "Restrict to your public IP (/32)"
  type        = string
}

variable "allowed_k8s_api_cidr" {
  description = "Restrict to your public IP or CI runner CIDR"
  type        = string
}

variable "instance_type" {
  type    = string
  default = "t3.small"
}

variable "node_count" {
  type    = number
  default = 1
}

variable "ssh_public_key" {
  description = "SSH public key string for EC2 access"
  type        = string
}

variable "backup_retention_days" {
  type    = number
  default = 14
}
