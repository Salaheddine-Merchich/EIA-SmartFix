output "subnet_id" {
  value = azurerm_subnet.public.id
}

output "nsg_id" {
  value = azurerm_network_security_group.k3s.id
}

output "public_ip_id" {
  value = azurerm_public_ip.k3s.id
}

output "public_ip_address" {
  value = azurerm_public_ip.k3s.ip_address
}
