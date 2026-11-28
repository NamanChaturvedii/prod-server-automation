variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "domain" {
  description = "Subdomain delegated from Hostinger to Route 53"
  type        = string
  default     = "apps.namanchat.online"
}

variable "backup_bucket_name" {
  type    = string
  default = "naman-prod-backups-287629436195"
}

variable "backup_retention_days" {
  type    = number
  default = 30
}
