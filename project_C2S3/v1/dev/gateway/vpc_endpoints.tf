# VPC Endpoints for ECR and S3 access from SOAR VPC (private subnet)
# This enables ECS tasks in the private SOAR VPC to pull container images from ECR

# Security group for VPC endpoints - allows HTTPS (443) from SOAR VPC
resource "aws_security_group" "vpc_endpoints" {
  name        = "${var.environment}-vpc-endpoints-sg"
  description = "Security group for VPC endpoints (ECR, S3)"
  vpc_id      = try(data.terraform_remote_state.vpc.outputs.soar_vpc_id, "vpc-87654321")

  # Allow HTTPS inbound from SOAR VPC
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.soar_vpc_cidr]
    description = "HTTPS from SOAR VPC"
  }

  # Allow all outbound
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All outbound traffic"
  }

  tags = {
    Name = "${var.environment}-vpc-endpoints-sg"
  }
}

# ECR API VPC Endpoint - for pulling images
resource "aws_vpc_endpoint" "ecr_api" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.soar_vpc_id, "vpc-87654321")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.ecr.api"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  security_group_ids = [aws_security_group.vpc_endpoints.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids, ["subnet-87654321"])

  tags = {
    Name = "${var.environment}-ecr-api-endpoint"
  }
}

# ECR DKR (Docker) VPC Endpoint - for pulling layers
resource "aws_vpc_endpoint" "ecr_dkr" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.soar_vpc_id, "vpc-87654321")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.ecr.dkr"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  security_group_ids = [aws_security_group.vpc_endpoints.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids, ["subnet-87654321"])

  tags = {
    Name = "${var.environment}-ecr-dkr-endpoint"
  }
}

# S3 Gateway VPC Endpoint - for accessing S3 (logs, artifacts)
resource "aws_vpc_endpoint" "s3" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.soar_vpc_id, "vpc-87654321")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.s3"
  vpc_endpoint_type   = "Gateway"
  route_table_ids     = [try(data.terraform_remote_state.subnet.outputs.soar_private_route_table_id, "rtb-12345678")]

  tags = {
    Name = "${var.environment}-s3-endpoint"
  }
}

# CloudWatch Logs VPC Endpoint - for ECS task logs
resource "aws_vpc_endpoint" "logs" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.soar_vpc_id, "vpc-87654321")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.logs"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  security_group_ids = [aws_security_group.vpc_endpoints.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids, ["subnet-87654321"])

  tags = {
    Name = "${var.environment}-logs-endpoint"
  }
}

# Secrets Manager VPC Endpoint for Hub VPC (Lambda access)
resource "aws_vpc_endpoint" "secretsmanager_hub" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.secretsmanager"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  security_group_ids = [aws_security_group.lambda.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids, ["subnet-12345678"])

  tags = {
    Name = "${var.environment}-secretsmanager-endpoint"
  }

  depends_on = [aws_security_group.lambda]
}

# SNS VPC Endpoint for Hub VPC (Lambda SNS publishing)
resource "aws_vpc_endpoint" "sns_hub" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.sns"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  security_group_ids = [aws_security_group.lambda.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids, ["subnet-12345678"])

  tags = {
    Name = "${var.environment}-sns-endpoint"
  }

  depends_on = [aws_security_group.lambda]
}

# SQS VPC Endpoint - for event queuing
resource "aws_vpc_endpoint" "sqs" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.soar_vpc_id, "vpc-87654321")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.sqs"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  security_group_ids = [aws_security_group.vpc_endpoints.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids, ["subnet-87654321"])

  tags = {
    Name = "${var.environment}-sqs-endpoint"
  }
}

# Data source for current region
data "aws_region" "current" {}

resource "aws_vpc_endpoint" "ec2_hub" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.ec2"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = false

  security_group_ids = [aws_security_group.lambda.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids, ["subnet-12345678"])

  tags = {
    Name = "${var.environment}-ec2-endpoint"
  }

  depends_on = [aws_security_group.lambda]
}

# Lambda VPC Endpoint - for triggering actions
resource "aws_vpc_endpoint" "lambda" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.soar_vpc_id, "vpc-87654321")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.lambda"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  security_group_ids = [aws_security_group.vpc_endpoints.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids, ["subnet-87654321"])

  tags = {
    Name = "${var.environment}-lambda-endpoint"
  }
}

# SNS VPC Endpoint for SOAR - for firing alerts
resource "aws_vpc_endpoint" "sns_soar" {
  vpc_id              = try(data.terraform_remote_state.vpc.outputs.soar_vpc_id, "vpc-87654321")
  service_name        = "com.amazonaws.${data.aws_region.current.name}.sns"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  security_group_ids = [aws_security_group.vpc_endpoints.id]
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids, ["subnet-87654321"])

  tags = {
    Name = "${var.environment}-soar-sns-endpoint"
  }
}
