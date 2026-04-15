# Monitoring infrastructure - Prometheus, Grafana, Loki
# ECS Cluster for monitoring stack

resource "aws_ecs_cluster" "monitoring" {
  name = "${var.environment}-monitoring-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name = "${var.environment}-monitoring-cluster"
  }
}

resource "aws_cloudwatch_log_group" "monitoring_logs" {
  name              = "/ecs/monitoring"
  retention_in_days = 3

  tags = {
    Name = "monitoring-logs"
  }
}
