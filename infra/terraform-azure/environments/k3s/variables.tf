variable "project" {
  type    = string
  default = "eia-smartfix"
}

variable "environment" {
  type    = string
  default = "cloud"
}

variable "location" {
  type    = string
  default = "francecentral"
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
  description = "CIDR allowed for SSH (use your public IP/32 or 0.0.0.0/0 temporarily)"
  type        = string
}

variable "allowed_k8s_api_cidr" {
  description = "CIDR allowed for Kubernetes API 6443 (required for GitHub Actions CD/rollback)"
  type        = string
}

variable "vm_size" {
  type    = string
  default = "Standard_B2s"
}

variable "os_disk_size_gb" {
  type    = number
  default = 32
}

variable "admin_username" {
  type    = string
  default = "azureuser"
}

variable "ssh_public_key" {
  type = string
}

variable "backup_retention_days" {
  type    = number
  default = 7
}
