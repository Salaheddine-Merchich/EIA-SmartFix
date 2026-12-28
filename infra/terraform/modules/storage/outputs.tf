output "backup_bucket_name" {
  description = "S3 bucket storing database backups and documents"
  value       = aws_s3_bucket.backups.id
}

output "backup_bucket_arn" {
  description = "ARN of the backup S3 bucket"
  value       = aws_s3_bucket.backups.arn
}
