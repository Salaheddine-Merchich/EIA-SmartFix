output "vm_id" {
  value = azurerm_linux_virtual_machine.k3s.id
}

output "vm_name" {
  value = azurerm_linux_virtual_machine.k3s.name
}

output "private_ip_address" {
  value = azurerm_network_interface.k3s.private_ip_address
}
