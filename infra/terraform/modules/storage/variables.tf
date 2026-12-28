variable "project" {
  type = string
}

variable "environment" {
  type = string
}

variable "backup_retention_days" {
  description = "Retention period for DB backups in S3"
  type        = number
  default     = 30
}
