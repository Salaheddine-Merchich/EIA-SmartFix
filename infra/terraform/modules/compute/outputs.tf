output "node_public_ips" {
  description = "Public IP addresses of K3s cluster nodes"
  value       = aws_instance.k3s_node[*].public_ip
}

output "node_private_ips" {
  description = "Private IP addresses of K3s cluster nodes"
  value       = aws_instance.k3s_node[*].private_ip
}

output "node_ids" {
  description = "EC2 instance IDs"
  value       = aws_instance.k3s_node[*].id
}
