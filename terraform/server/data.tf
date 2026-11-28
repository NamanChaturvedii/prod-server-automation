data "terraform_remote_state" "persistent" {
  backend = "s3"
  config = {
    bucket = "naman-tfstate-287629436195"
    key    = "prod-server/persistent.tfstate"
    region = "ap-south-1"
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

locals {
  eip_ip        = data.terraform_remote_state.persistent.outputs.eip_public_ip
  eip_alloc_id  = data.terraform_remote_state.persistent.outputs.eip_allocation_id
  backup_bucket = data.terraform_remote_state.persistent.outputs.backup_bucket_name
  backup_arn    = data.terraform_remote_state.persistent.outputs.backup_bucket_arn
  subnet_id     = sort(data.aws_subnets.default.ids)[0]
}
