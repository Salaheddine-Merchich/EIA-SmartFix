output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "vm_name" {
  value = module.compute.vm_name
}

output "public_ip_address" {
  value = module.network.public_ip_address
}

output "private_ip_address" {
  value = module.compute.private_ip_address
}

output "admin_username" {
  value = var.admin_username
}

output "backup_storage_account" {
  value = module.storage.storage_account_name
}

output "staging_url" {
  value = "http://staging.${module.network.public_ip_address}.nip.io"
}

output "prod_url" {
  value = "http://prod.${module.network.public_ip_address}.nip.io"
}
