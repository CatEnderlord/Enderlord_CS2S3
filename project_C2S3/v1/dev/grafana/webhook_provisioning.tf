# Grafana Dashboard File (Manual Import Only)
# The dashboard.json file is available in the grafana module directory
# To use: Login to Grafana > Click "+" > Import > Upload dashboard.json

# Make dashboard available for import
resource "local_file" "grafana_dashboard" {
  content  = file("${path.module}/dashboard.json")
  filename = "${path.module}/dashboard-import.json"

  lifecycle {
    ignore_changes = all
  }
}

# Storage for future webhook token if needed
resource "random_password" "webhook_token" {
  length  = 32
  special = true
}

resource "aws_secretsmanager_secret" "grafana_webhook_token" {
  name                           = "${var.environment}/grafana/webhook-token"
  recovery_window_in_days        = 0
  force_overwrite_replica_secret = true

  tags = {
    Name = "${var.environment}-grafana-webhook-token"
  }
}

resource "aws_secretsmanager_secret_version" "grafana_webhook_token" {
  secret_id     = aws_secretsmanager_secret.grafana_webhook_token.id
  secret_string = random_password.webhook_token.result
}
