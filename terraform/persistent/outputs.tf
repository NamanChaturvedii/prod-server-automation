output "backup_bucket_name" {
  value = aws_s3_bucket.backups.bucket
}

output "backup_bucket_arn" {
  value = aws_s3_bucket.backups.arn
}

output "eip_allocation_id" {
  value = aws_eip.server.allocation_id
}

output "eip_public_ip" {
  description = "Point *.apps.namanchat.online here in Hostinger"
  value       = aws_eip.server.public_ip
}
