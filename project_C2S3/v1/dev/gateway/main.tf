# Main gateway routing and connectivity setup
# Public routing is handled by the VPC module's internet gateway
# This module focuses on NAT instance configuration and security group management

# We use fck-nat for the monitoring VPC to save costs. See grafana_fck_nat.tf for details.

output "monitoring_private_route_table_id" {
  value       = data.terraform_remote_state.subnet.outputs.monitoring_private_route_table_id
  description = "Route table ID for monitoring private subnets (managed by subnet module)"
}
