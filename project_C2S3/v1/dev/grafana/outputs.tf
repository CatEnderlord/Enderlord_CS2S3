output "grafana_instance_id" {
  value       = try(aws_instance.grafana[0].id, null)
  description = "ID of the Grafana EC2 instance"
}

output "grafana_private_ip" {
  value       = try(aws_instance.grafana[0].private_ip, null)
  description = "Private IP address of Grafana server"
}

output "grafana_admin_password" {
  value       = try(random_password.grafana_admin.result, null)
  sensitive   = true
  description = "Admin password for Grafana (store in Secrets Manager))"
}

output "grafana_security_group_id" {
  value       = try(aws_security_group.grafana[0].id, null)
  description = "ID of the Grafana security group"
}

output "cloudwatch_dashboard_url" {
  value       = try("https://console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.soar[0].dashboard_name}", null)
  description = "URL to CloudWatch dashboard"
}

output "cloudwatch_log_group_name" {
  value       = try(aws_cloudwatch_log_group.grafana[0].name, null)
  description = "CloudWatch log group name for Grafana"
}

output "webhook_token" {
  value       = try(random_password.webhook_token.result, null)
  sensitive   = true
  description = "Webhook authentication token for Grafana"
}

output "grafana_webhook_secret_arn" {
  value       = try(aws_secretsmanager_secret.grafana_webhook_token.arn, null)
  description = "ARN of the Secrets Manager secret containing webhook token"
}

output "grafana_webhook_url" {
  value       = "Configured via provisioning - see webhook_provisioning.tf"
  description = "Webhook URL for Lambda integration (configured automatically)"
}

# Monitoring & Alerting Outputs
output "grafana_alerts_sns_topic_arn" {
  value       = try(aws_sns_topic.grafana_alerts[0].arn, null)
  description = "SNS Topic ARN for Grafana infrastructure alerts"
}

output "grafana_alerts_sns_topic_name" {
  value       = try(aws_sns_topic.grafana_alerts[0].name, null)
  description = "SNS Topic name for Grafana infrastructure alerts"
}

output "grafana_status_check_alarm_name" {
  value       = try(aws_cloudwatch_metric_alarm.grafana_status_check[0].alarm_name, null)
  description = "CloudWatch alarm name for Grafana instance status checks"
}

output "grafana_cpu_alarm_name" {
  value       = try(aws_cloudwatch_metric_alarm.grafana_cpu_high[0].alarm_name, null)
  description = "CloudWatch alarm name for high Grafana CPU utilization"
}

output "grafana_memory_alarm_name" {
  value       = try(aws_cloudwatch_metric_alarm.grafana_memory_low[0].alarm_name, null)
  description = "CloudWatch alarm name for low Grafana memory"
}

output "alarm_names" {
  value = concat(
    try([aws_cloudwatch_metric_alarm.db_connections[0].alarm_name], []),
    try([aws_cloudwatch_metric_alarm.ecs_cpu[0].alarm_name], []),
    try([aws_cloudwatch_metric_alarm.grafana_status_check[0].alarm_name], []),
    try([aws_cloudwatch_metric_alarm.grafana_cpu_high[0].alarm_name], []),
    try([aws_cloudwatch_metric_alarm.grafana_memory_low[0].alarm_name], [])
  )
  description = "List of all created CloudWatch alarm names for monitoring"
}
