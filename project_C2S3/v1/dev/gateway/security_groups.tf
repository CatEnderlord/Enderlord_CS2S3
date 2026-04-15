# Security group for grafana-fck-nat instance
resource "aws_security_group" "grafana_fck_nat" {
  name        = "${var.environment}-grafana-fck-nat-sg"
  description = "Security group for grafana-fck-nat instance"
  vpc_id      = data.terraform_remote_state.vpc.outputs.monitoring_vpc_id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [data.terraform_remote_state.vpc.outputs.monitoring_vpc_cidr]
    description = "Allow all inbound from monitoring VPC"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name = "${var.environment}-grafana-fck-nat-sg"
  }
}

resource "aws_security_group" "fck_nat" {
  name        = "${var.environment}-fck-nat-sg"
  description = "Security group for fck-nat instance"
  vpc_id      = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")

  # Allow outbound traffic to anywhere
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow inbound SSH from specific IPs (configure as needed)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # CHANGE THIS to your IP
  }

  # Allow inbound from VPCs (all traffic)
  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr, var.soar_vpc_cidr, var.monitoring_vpc_cidr]
  }

  tags = {
    Name = "${var.environment}-fck-nat-sg"
  }
}

# Security group for ECS services
resource "aws_security_group" "ecs" {
  name        = "${var.environment}-ecs-sg"
  description = "Security group for ECS services"
  vpc_id      = data.terraform_remote_state.vpc.outputs.hub_vpc_id

  # Allow all outbound
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow from ALB
  ingress {
    from_port       = 0
    to_port         = 65535
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  # Allow within ECS SG
  ingress {
    from_port       = 0
    to_port         = 65535
    protocol        = "tcp"
    self            = true
  }

  tags = {
    Name = "${var.environment}-ecs-sg"
  }
}

# Security group for ALB
resource "aws_security_group" "alb" {
  name        = "${var.environment}-alb-sg"
  description = "Security group for ALB"
  vpc_id      = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")

  # Allow HTTP
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow HTTPS
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow all outbound
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.environment}-alb-sg"
  }
}

# Security group for RDS
resource "aws_security_group" "rds" {
  name        = "${var.environment}-rds-sg"
  description = "Security group for RDS"
  vpc_id      = data.terraform_remote_state.vpc.outputs.hub_vpc_id

  # Allow PostgreSQL from VPC (ECS, Lambda, and Grafana)
  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr, var.monitoring_vpc_cidr]
    description = "PostgreSQL from VPCs (ECS, Lambda, and Monitoring)"
  }

  # Allow PostgreSQL from VPN Clients
  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["172.27.0.0/16", "172.31.0.0/16"]
    description = "PostgreSQL from VPN Clients"
  }

  # Allow all outbound
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.environment}-rds-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Security group for Lambda functions
resource "aws_security_group" "lambda" {
  name        = "${var.environment}-lambda-sg"
  description = "Security group for Lambda functions"
  vpc_id      = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")

  # Allow HTTPS inbound from VPC CIDR (for VPC endpoints attached to this SG)
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
    description = "HTTPS from VPC (for Secrets Manager and SNS endpoints)"
  }

  # Allow DNS (53) outbound for domain resolution
  egress {
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "DNS for Secrets Manager and other services"
  }

  # Allow HTTPS outbound for external services and VPC endpoints
  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS for Secrets Manager, SNS, and other services"
  }

  # Allow PostgreSQL (5432) outbound to anywhere in VPC
  egress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
    description = "PostgreSQL access to RDS in VPC"
  }

  tags = {
    Name = "${var.environment}-lambda-sg"
  }
}

# Security group for CI/CD Runner
resource "aws_security_group" "runner" {
  name        = "${var.environment}-runner-sg"
  description = "Security group for CI/CD Runner"
  vpc_id      = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")

  # Allow SSH
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # CHANGE THIS
  }

  # Allow all outbound
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.environment}-runner-sg"
  }
}

# Security group for VPN access
resource "aws_security_group" "vpn" {
  name        = "${var.environment}-vpn-sg"
  description = "Security group for VPN access to protected resources"
  vpc_id      = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")

  # Allow all traffic (VPN tunnel handles encryption)
  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "tcp"
    cidr_blocks = [var.on_prem_cidr]
    description = "Allow all TCP from VPN clients"
  }

  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "udp"
    cidr_blocks = [var.on_prem_cidr]
    description = "Allow all UDP from VPN clients"
  }

  # Allow all outbound
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.environment}-vpn-sg"
  }
}
