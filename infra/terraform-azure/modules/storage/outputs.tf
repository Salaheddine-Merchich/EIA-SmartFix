output "storage_account_name" {
  value = azurerm_storage_account.backups.name
}

output "backup_container_name" {
  value = azurerm_storage_container.backups.name
}
