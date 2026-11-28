output "instance_id" {
  value = aws_instance.prod.id
}

output "public_ip" {
  value = local.eip_ip
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/prod-server ubuntu@${local.eip_ip}"
}
