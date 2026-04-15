output "fck_nat_eip" {
  value = aws_eip.fck_nat.public_ip
}

output "fck_nat_instance_id" {
  value = aws_instance.fck_nat.id
}

output "igw_id" {
  value = local.hub_igw_id
}

output "ecs_sg_id" {
  value = aws_security_group.ecs.id
}

output "alb_sg_id" {
  value = aws_security_group.alb.id
}

output "rds_sg_id" {
  value = aws_security_group.rds.id
}

output "lambda_sg_id" {
  value = aws_security_group.lambda.id
}

output "runner_sg_id" {
  value = aws_security_group.runner.id
}

output "fck_nat_sg_id" {
  value = aws_security_group.fck_nat.id
}

output "vpn_sg_id" {
  value       = aws_security_group.vpn.id
  description = "Security group for VPN access"
}

output "fck_nat_network_interface_id" {
  value = aws_instance.fck_nat.primary_network_interface_id
}

output "grafana_fck_nat_network_interface_id" {
  value = aws_instance.grafana_fck_nat.primary_network_interface_id
}

output "grafana_fck_nat_instance_id" {
  value = aws_instance.grafana_fck_nat.id
}
