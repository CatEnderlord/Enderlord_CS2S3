# Public Hosted Zone for enderinnovatech.com
resource "aws_route53_zone" "public" {
  name = var.public_domain_name

  tags = {
    Name = "${var.environment}-public-zone"
  }
}

# Private Hosted Zone for internal DNS
resource "aws_route53_zone" "private" {
  name = "internal.innovatech"

  vpc {
    vpc_id     = data.terraform_remote_state.vpc.outputs.hub_vpc_id
    vpc_region = "us-east-1"
  }

  tags = {
    Name = "${var.environment}-private-zone"
  }
}

# DNS record for RDS endpoint
resource "aws_route53_record" "rds" {
  zone_id = aws_route53_zone.private.zone_id
  name    = "database.internal.innovatech"
  type    = "CNAME"
  ttl     = 300
  records = [try(data.terraform_remote_state.database.outputs.rds_host, "database-pending.internal.innovatech")]
}

# Data sources
data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "${path.module}/../vpc/terraform.tfstate"
  }
}

data "terraform_remote_state" "database" {
  backend = "local"
  config = {
    path = "${path.module}/../database/terraform.tfstate"
  }
}
