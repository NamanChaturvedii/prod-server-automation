resource "aws_key_pair" "prod" {
  key_name   = "prod-server"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "aws_security_group" "prod" {
  name        = "prod-server-sg"
  description = "SSH from my IP, HTTP/HTTPS from anywhere"
  vpc_id      = data.aws_vpc.default.id
  tags = {
    Name = "prod-server-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.prod.id
  description       = "SSH from my IP only"
  cidr_ipv4         = "${var.my_ip}/32"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.prod.id
  description       = "HTTP - LetsEncrypt and redirect"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "https" {
  security_group_id = aws_security_group.prod.id
  description       = "HTTPS"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.prod.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_iam_role" "prod" {
  name = "prod-server-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "backups" {
  name = "s3-backups"
  role = aws_iam_role.prod.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = local.backup_arn
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject"]
        Resource = "${local.backup_arn}/*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecr_read" {
  role       = aws_iam_role.prod.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.prod.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "prod" {
  name = "prod-server-profile"
  role = aws_iam_role.prod.name
}

resource "aws_instance" "prod" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = local.subnet_id
  vpc_security_group_ids = [aws_security_group.prod.id]
  key_name               = aws_key_pair.prod.key_name
  iam_instance_profile   = aws_iam_instance_profile.prod.name

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_gb
    encrypted   = true
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  tags = {
    Name = "prod-server"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_eip_association" "prod" {
  allocation_id = local.eip_alloc_id
  instance_id   = aws_instance.prod.id
}

resource "local_file" "inventory" {
  filename        = "${path.module}/../../ansible/inventory/hosts.ini"
  file_permission = "0644"
  content         = <<-EOT
    [prod]
    prod-server ansible_host=${local.eip_ip} ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/prod-server

    [prod:vars]
    backup_bucket=${local.backup_bucket}
    aws_region=${var.region}
  EOT
}
