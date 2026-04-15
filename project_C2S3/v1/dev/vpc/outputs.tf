output "hub_vpc_id" {
  value = module.hub_vpc.vpc_id
}

output "hub_vpc_cidr" {
  value = module.hub_vpc.vpc_cidr
}

output "hub_public_subnet_ids" {
  value = module.hub_vpc.public_subnet_ids
}

output "hub_private_subnet_ids" {
  value = module.hub_vpc.private_subnet_ids
}

output "soar_vpc_id" {
  value = module.soar_vpc.vpc_id
}

output "soar_vpc_cidr" {
  value = module.soar_vpc.vpc_cidr
}

output "soar_public_subnet_ids" {
  value = module.soar_vpc.public_subnet_ids
}

output "soar_private_subnet_ids" {
  value = module.soar_vpc.private_subnet_ids
}

output "monitoring_vpc_id" {
  value = module.monitoring_vpc.vpc_id
}

output "monitoring_vpc_cidr" {
  value = module.monitoring_vpc.vpc_cidr
}

output "monitoring_public_subnet_ids" {
  value = module.monitoring_vpc.public_subnet_ids
}

output "monitoring_private_subnet_ids" {
  value = module.monitoring_vpc.private_subnet_ids
}

output "hub_to_soar_peering_id" {
  value = aws_vpc_peering_connection.hub_to_soar.id
}

output "hub_to_monitoring_peering_id" {
  value = aws_vpc_peering_connection.hub_to_monitoring.id
}

output "soar_to_monitoring_peering_id" {
  value = aws_vpc_peering_connection.soar_to_monitoring.id
}

output "internet_gateway_id" {
  value = module.hub_vpc.internet_gateway_id
}

output "hub_public_route_table_id" {
  value = module.hub_vpc.public_route_table_id
  description = "Public route table ID for hub VPC (needed for VPN routing)"
}

output "soar_public_route_table_id" {
  value = module.soar_vpc.public_route_table_id
  description = "Public route table ID for SOAR VPC"
}

output "monitoring_public_route_table_id" {
  value = module.monitoring_vpc.public_route_table_id
  description = "Public route table ID for monitoring VPC"
}
