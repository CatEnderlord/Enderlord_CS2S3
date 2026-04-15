# Hub VPC
module "hub_vpc" {
  source = "../../modules/vpc"

  cidr_block         = var.vpc_cidr
  environment        = var.environment
  availability_zones = var.availability_zones
}

# SOAR Spoke VPC
module "soar_vpc" {
  source = "../../modules/vpc"

  cidr_block         = var.soar_vpc_cidr
  environment        = "${var.environment}-soar"
  availability_zones = var.availability_zones
}

# Monitoring Spoke VPC
module "monitoring_vpc" {
  source = "../../modules/vpc"

  cidr_block         = var.monitoring_vpc_cidr
  environment        = "${var.environment}-monitoring"
  availability_zones = var.availability_zones
}

# VPC Peering: Hub to SOAR
resource "aws_vpc_peering_connection" "hub_to_soar" {
  vpc_id      = module.hub_vpc.vpc_id
  peer_vpc_id = module.soar_vpc.vpc_id

  tags = {
    Name = "${var.environment}-hub-to-soar-peer"
  }
}

resource "aws_vpc_peering_connection_accepter" "hub_to_soar" {
  vpc_peering_connection_id = aws_vpc_peering_connection.hub_to_soar.id
  auto_accept               = true
}

# VPC Peering: Hub to Monitoring
resource "aws_vpc_peering_connection" "hub_to_monitoring" {
  vpc_id      = module.hub_vpc.vpc_id
  peer_vpc_id = module.monitoring_vpc.vpc_id

  tags = {
    Name = "${var.environment}-hub-to-monitoring-peer"
  }
}

resource "aws_vpc_peering_connection_accepter" "hub_to_monitoring" {
  vpc_peering_connection_id = aws_vpc_peering_connection.hub_to_monitoring.id
  auto_accept               = true
}

# VPC Peering: SOAR to Monitoring
resource "aws_vpc_peering_connection" "soar_to_monitoring" {
  vpc_id      = module.soar_vpc.vpc_id
  peer_vpc_id = module.monitoring_vpc.vpc_id

  tags = {
    Name = "${var.environment}-soar-to-monitoring-peer"
  }
}

resource "aws_vpc_peering_connection_accepter" "soar_to_monitoring" {
  vpc_peering_connection_id = aws_vpc_peering_connection.soar_to_monitoring.id
  auto_accept               = true
}
