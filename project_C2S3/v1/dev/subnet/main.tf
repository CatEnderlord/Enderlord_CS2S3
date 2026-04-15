# Private route table for Hub VPC - will route to NAT or fck-nat
resource "aws_route_table" "hub_private" {
  vpc_id = data.terraform_remote_state.vpc.outputs.hub_vpc_id

  tags = {
    Name = "${var.environment}-hub-private-rt"
  }
}

# Associate private subnets with private route table
resource "aws_route_table_association" "hub_private" {
  count          = length(data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids)
  subnet_id      = data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids[count.index]
  route_table_id = aws_route_table.hub_private.id
}

# Private route tables for SOAR VPC
resource "aws_route_table" "soar_private" {
  vpc_id = data.terraform_remote_state.vpc.outputs.soar_vpc_id

  tags = {
    Name = "${var.environment}-soar-private-rt"
  }
}

resource "aws_route_table_association" "soar_private" {
  count          = length(data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids)
  subnet_id      = data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids[count.index]
  route_table_id = aws_route_table.soar_private.id
}

# Private route tables for monitoring VPC
resource "aws_route_table" "monitoring_private" {
  vpc_id = data.terraform_remote_state.vpc.outputs.monitoring_vpc_id

  tags = {
    Name = "${var.environment}-monitoring-private-rt"
  }
}

resource "aws_route_table_association" "monitoring_private" {
  count          = length(data.terraform_remote_state.vpc.outputs.monitoring_private_subnet_ids)
  subnet_id      = data.terraform_remote_state.vpc.outputs.monitoring_private_subnet_ids[count.index]
  route_table_id = aws_route_table.monitoring_private.id
}

# Routes to VPC Peering for hub VPC private route table
resource "aws_route" "hub_to_soar" {
  route_table_id            = aws_route_table.hub_private.id
  destination_cidr_block    = var.soar_vpc_cidr
  vpc_peering_connection_id = data.terraform_remote_state.vpc.outputs.hub_to_soar_peering_id
}

resource "aws_route" "hub_to_monitoring" {
  route_table_id            = aws_route_table.hub_private.id
  destination_cidr_block    = var.monitoring_vpc_cidr
  vpc_peering_connection_id = data.terraform_remote_state.vpc.outputs.hub_to_monitoring_peering_id
}

# Routes to VPC Peering for SOAR VPC
resource "aws_route" "soar_to_hub" {
  route_table_id            = aws_route_table.soar_private.id
  destination_cidr_block    = var.vpc_cidr
  vpc_peering_connection_id = data.terraform_remote_state.vpc.outputs.hub_to_soar_peering_id
}

resource "aws_route" "soar_to_monitoring" {
  route_table_id            = aws_route_table.soar_private.id
  destination_cidr_block    = var.monitoring_vpc_cidr
  vpc_peering_connection_id = data.terraform_remote_state.vpc.outputs.soar_to_monitoring_peering_id
}

# Routes to VPC Peering for monitoring VPC
resource "aws_route" "monitoring_to_hub" {
  route_table_id            = aws_route_table.monitoring_private.id
  destination_cidr_block    = var.vpc_cidr
  vpc_peering_connection_id = data.terraform_remote_state.vpc.outputs.hub_to_monitoring_peering_id
}

resource "aws_route" "monitoring_to_soar" {
  route_table_id            = aws_route_table.monitoring_private.id
  destination_cidr_block    = var.soar_vpc_cidr
  vpc_peering_connection_id = data.terraform_remote_state.vpc.outputs.soar_to_monitoring_peering_id
}

# Route to fck_nat moved to gateway module to avoid circular dependency



# Routes for HUB PUBLIC subnet (needed for VPN to reach other VPCs)
# VPN is deployed in hub_public_subnet and needs routes to monitoring_vpc and soar_vpc through peering
resource "aws_route" "hub_public_to_monitoring" {
  route_table_id            = data.terraform_remote_state.vpc.outputs.hub_public_route_table_id
  destination_cidr_block    = var.monitoring_vpc_cidr
  vpc_peering_connection_id = data.terraform_remote_state.vpc.outputs.hub_to_monitoring_peering_id
}

resource "aws_route" "hub_public_to_soar" {
  route_table_id            = data.terraform_remote_state.vpc.outputs.hub_public_route_table_id
  destination_cidr_block    = var.soar_vpc_cidr
  vpc_peering_connection_id = data.terraform_remote_state.vpc.outputs.hub_to_soar_peering_id
}

# Data source for terraform remote state
data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "${path.module}/../vpc/terraform.tfstate"
  }
}
