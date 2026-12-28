variable "project" {
  type = string
}

variable "environment" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "security_group_id" {
  type = string
}

variable "instance_type" {
  description = "EC2 instance type (t3.small/t3.medium recommended for K3s + app)"
  type        = string
  default     = "t3.small"
}

variable "root_volume_size_gb" {
  description = "Root EBS volume size in GB"
  type        = number
  default     = 30
}

variable "node_count" {
  description = "Number of Kubernetes host nodes"
  type        = number
  default     = 1
}

variable "ssh_public_key" {
  description = "SSH public key for Ansible provisioning"
  type        = string
}
