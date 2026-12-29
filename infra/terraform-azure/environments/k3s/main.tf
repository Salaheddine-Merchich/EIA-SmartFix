locals {
  tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project}-${var.environment}"
  location = var.location
  tags     = local.tags
}

module "network" {
  source = "../../modules/network"

  project              = var.project
  environment          = var.environment
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  vnet_cidr            = var.vnet_cidr
  public_subnet_cidr   = var.public_subnet_cidr
  allowed_ssh_cidr     = var.allowed_ssh_cidr
  allowed_k8s_api_cidr = var.allowed_k8s_api_cidr
  tags                 = local.tags
}

module "compute" {
  source = "../../modules/compute"

  project             = var.project
  environment         = var.environment
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = module.network.subnet_id
  public_ip_id        = module.network.public_ip_id
  vm_size             = var.vm_size
  os_disk_size_gb     = var.os_disk_size_gb
  admin_username      = var.admin_username
  ssh_public_key      = var.ssh_public_key
  tags                = local.tags
}

module "storage" {
  source = "../../modules/storage"

  project               = var.project
  environment           = var.environment
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  backup_retention_days = var.backup_retention_days
  tags                  = local.tags
}
