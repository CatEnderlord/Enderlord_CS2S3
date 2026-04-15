output "monitoring_cluster_name" {
  value = aws_ecs_cluster.monitoring.name
}

output "monitoring_log_group" {
  value = aws_cloudwatch_log_group.monitoring_logs.name
}
