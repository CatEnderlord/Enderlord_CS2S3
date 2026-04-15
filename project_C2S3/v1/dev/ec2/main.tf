# CI/CD Runner EC2 Instance

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]  # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

resource "aws_instance" "runner" {
  ami                      = data.aws_ami.ubuntu.id
  instance_type            = var.runner_instance_type

  instance_market_options {
    market_type = "spot"
  }

  subnet_id                = data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids[0]
  vpc_security_group_ids   = [data.terraform_remote_state.gateway.outputs.runner_sg_id]
  iam_instance_profile     = data.terraform_remote_state.iam.outputs.runner_instance_profile_name

  user_data_base64 = base64encode(file("${path.module}/user_data.sh"))

  associate_public_ip_address = false

  root_block_device {
    volume_size           = 50
    volume_type          = "gp3"
    delete_on_termination = true
    encrypted            = true
  }

  tags = {
    Name = "${var.environment}-runner"
  }

  depends_on = [data.terraform_remote_state.iam]
}

# Data sources
data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "${path.module}/../vpc/terraform.tfstate"
  }
}

data "terraform_remote_state" "gateway" {
  backend = "local"
  config = {
    path = "${path.module}/../gateway/terraform.tfstate"
  }
}

data "terraform_remote_state" "iam" {
  backend = "local"
  config = {
    path = "${path.module}/../iam/terraform.tfstate"
  }
}
