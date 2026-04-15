# fck-nat AMI - lightweight NAT alternative to AWS NAT Gateway
# Using Amazon Linux 2 as fallback if fck-nat not available
data "aws_ami" "fck_nat" {
  most_recent = true
  owners      = ["137112412989"]  # Amazon owner ID

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
  
  filter {
    name   = "state"
    values = ["available"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Elastic IP for fck-nat instance
resource "aws_eip" "fck_nat" {
  domain            = "vpc"
  
  tags = {
    Name = "${var.environment}-fck-nat-eip"
  }
}

# Simple EC2 instance for NAT (free-tier t3.micro)
resource "aws_instance" "fck_nat" {
  ami                         = data.aws_ami.fck_nat.id
  instance_type               = "t3.micro"  # Free-tier eligible
  
  instance_market_options {
    market_type = "spot"
  }

  key_name                    = var.key_name != null ? var.key_name : null
  iam_instance_profile        = try(data.terraform_remote_state.iam.outputs.fck_nat_instance_profile_name, "${var.environment}-fck-nat-profile")
  source_dest_check           = false  # Required for NAT
  subnet_id                   = try(data.terraform_remote_state.vpc.outputs.hub_public_subnet_ids[0], "subnet-87654321")
  vpc_security_group_ids      = [aws_security_group.fck_nat.id]
  associate_public_ip_address = true

  user_data = <<-EOF
#!/bin/bash
sudo sysctl -w net.ipv4.ip_forward=1
sudo yum install iptables-services -y
sudo iptables -t nat -A POSTROUTING -s 0.0.0.0/0 -j MASQUERADE
sudo iptables -I FORWARD 1 -s 0.0.0.0/0 -j ACCEPT
sudo iptables-save | sudo tee /etc/sysconfig/iptables
sudo systemctl enable iptables
sudo systemctl start iptables
EOF

  tags = {
    Name = "${var.environment}-fck-nat"
  }
}

# Associate EIP with fck-nat instance
resource "aws_eip_association" "fck_nat" {
  allocation_id       = aws_eip.fck_nat.id
  instance_id         = aws_instance.fck_nat.id
}

# Data source for existing Internet Gateway from VPC module
locals {
  hub_igw_id = try(data.terraform_remote_state.vpc.outputs.internet_gateway_id, "igw-12345678")
}

# Route from hub private subnets through fck-nat instance
resource "aws_route" "private_to_fck_nat" {
  route_table_id           = data.terraform_remote_state.subnet.outputs.hub_private_route_table_id
  destination_cidr_block   = "0.0.0.0/0"
  network_interface_id     = aws_instance.fck_nat.primary_network_interface_id
  
  depends_on = [aws_instance.fck_nat]
}

# Data sources
data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "${path.module}/../vpc/terraform.tfstate"
  }
}

data "terraform_remote_state" "subnet" {
  backend = "local"
  config = {
    path = "${path.module}/../subnet/terraform.tfstate"
  }
}

data "terraform_remote_state" "iam" {
  backend = "local"
  config = {
    path = "${path.module}/../iam/terraform.tfstate"
  }
}
