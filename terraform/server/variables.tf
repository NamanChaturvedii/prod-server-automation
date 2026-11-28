variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "instance_type" {
  type    = string
  default = "t3.small"
}

variable "root_volume_gb" {
  type    = number
  default = 20
}

variable "my_ip" {
  description = "Your public IP for SSH (no /32)"
  type        = string
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/prod-server.pub"
}
