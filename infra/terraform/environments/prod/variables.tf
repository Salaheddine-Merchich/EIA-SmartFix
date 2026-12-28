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
  default = "prod"
}

variable "availability_zone" {
  type    = string
  default = "eu-west-3a"
}

variable "vpc_cidr" {
  type    = string
  default = "10.30.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.30.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.30.2.0/24"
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
  default = "t3.medium"
}

variable "node_count" {
  type    = number
  default = 2
}

variable "ssh_public_key" {
  description = "SSH public key string for EC2 access"
  type        = string
}

variable "backup_retention_days" {
  type    = number
  default = 30
}
