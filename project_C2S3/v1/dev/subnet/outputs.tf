output "hub_private_route_table_id" {
  value = aws_route_table.hub_private.id
}

output "soar_private_route_table_id" {
  value = aws_route_table.soar_private.id
}

output "monitoring_private_route_table_id" {
  value = aws_route_table.monitoring_private.id
}
