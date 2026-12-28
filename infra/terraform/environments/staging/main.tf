module "network" {
  source = "../../modules/network"

  project              = var.project
  environment          = var.environment
  vpc_cidr             = var.vpc_cidr
  public_subnet_cidr   = var.public_subnet_cidr
  private_subnet_cidr  = var.private_subnet_cidr
  availability_zone    = var.availability_zone
  allowed_ssh_cidr     = var.allowed_ssh_cidr
  allowed_k8s_api_cidr = var.allowed_k8s_api_cidr
}

module "compute" {
  source = "../../modules/compute"

  project           = var.project
  environment       = var.environment
  subnet_id         = module.network.public_subnet_id
  security_group_id = module.network.k3s_security_group_id
  instance_type     = var.instance_type
  node_count        = var.node_count
  ssh_public_key    = var.ssh_public_key
}

module "storage" {
  source = "../../modules/storage"

  project               = var.project
  environment           = var.environment
  backup_retention_days = var.backup_retention_days
}
