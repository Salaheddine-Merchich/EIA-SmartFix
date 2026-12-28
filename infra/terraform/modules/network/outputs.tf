output "vpc_id" {
  description = "VPC identifier"
  value       = aws_vpc.this.id
}

output "public_subnet_id" {
  description = "Public subnet identifier"
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "Private subnet identifier"
  value       = aws_subnet.private.id
}

output "k3s_security_group_id" {
  description = "Security group ID attached to K3s nodes"
  value       = aws_security_group.k3s_node.id
}
