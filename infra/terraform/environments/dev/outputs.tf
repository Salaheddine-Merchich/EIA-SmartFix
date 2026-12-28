output "vpc_id" {
  value = module.network.vpc_id
}

output "node_public_ips" {
  value = module.compute.node_public_ips
}

output "backup_bucket_name" {
  value = module.storage.backup_bucket_name
}
