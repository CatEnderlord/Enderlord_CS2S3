# Grafana + CloudWatch Monitoring Integration
# Deploys Grafana in the monitoring VPC and connects it to CloudWatch

terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

provider "tls" {
}

provider "local" {
}

# Grafana Server in Monitoring VPC
resource "aws_instance" "grafana" {
  count         = var.enable_grafana ? 1 : 0
  ami           = "ami-0fb0b230890ccd1e6" # Ubuntu 20.04 LTS
  instance_type = var.grafana_instance_type

  instance_market_options {
    market_type = "spot"
  }

  subnet_id              = data.terraform_remote_state.vpc.outputs.monitoring_private_subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.grafana[0].id]
  # Removed missing key_name "grafana-debug"

  iam_instance_profile = data.terraform_remote_state.iam.outputs.monitoring_instance_profile_name

  user_data_replace_on_change = true
  user_data_base64 = base64encode(<<-EOFSCRIPT
#!/bin/bash
apt-get update -y
apt-get install -y apt-transport-https software-properties-common wget gnupg
mkdir -p /etc/apt/keyrings/
wget -q -O - https://packages.grafana.com/gpg.key | gpg --batch --yes --dearmor | sudo tee /etc/apt/keyrings/grafana.gpg > /dev/null
echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" | sudo tee /etc/apt/sources.list.d/grafana.list
apt-get update -y
apt-get install -y grafana
systemctl daemon-reload
systemctl enable grafana-server
systemctl start grafana-server

# Install CloudWatch Agent
wget https://s3.amazonaws.com/amazoncloudwatch-agent/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb
dpkg -i -E ./amazon-cloudwatch-agent.deb

# Configure CloudWatch Agent for Grafana logs
cat << 'EOF_CW' > /opt/aws/amazon-cloudwatch-agent/bin/config.json
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "cwagent"
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/grafana/grafana.log",
            "log_group_name": "${aws_cloudwatch_log_group.grafana[0].name}",
            "log_stream_name": "{instance_id}"
          }
        ]
      }
    }
  }
}
EOF_CW

# Add cwagent to grafana group to read logs
usermod -a -G grafana cwagent
chmod 644 /var/log/grafana/grafana.log

/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -s -c file:/opt/aws/amazon-cloudwatch-agent/bin/config.json
EOFSCRIPT
  )

  monitoring = true

  tags = {
    Name        = "${var.environment}-grafana"
    Environment = var.environment
  }

  depends_on = [
    aws_security_group.grafana
  ]
}

# Grafana Security Group - Client VPN-only access
resource "aws_security_group" "grafana" {
  count       = var.enable_grafana ? 1 : 0
  name        = "${var.environment}-grafana-sg"
  description = "Security group for Grafana monitoring server - Client VPN access only"
  vpc_id      = data.terraform_remote_state.vpc.outputs.monitoring_vpc_id

  # Grafana web interface - Client VPN only (from VPN client IPs)
  ingress {
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = [data.terraform_remote_state.vpc.outputs.monitoring_vpc_cidr, data.terraform_remote_state.vpc.outputs.hub_vpc_cidr, "172.27.0.0/16"]
    description = "Grafana web interface"
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [data.terraform_remote_state.vpc.outputs.monitoring_vpc_cidr, data.terraform_remote_state.vpc.outputs.hub_vpc_cidr, "172.27.0.0/16"]
    description = "SSH access"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name        = "${var.environment}-grafana-sg"
    Environment = var.environment
  }
}

# CloudWatch Log Group for Grafana
resource "aws_cloudwatch_log_group" "grafana" {
  count             = var.enable_grafana ? 1 : 0
  name_prefix       = "/aws/grafana/${var.environment}-"
  retention_in_days = var.grafana_log_retention

  tags = {
    Name        = "${var.environment}-grafana-logs"
    Environment = var.environment
  }
}

# CloudWatch Dashboard for SOAR Monitoring
resource "aws_cloudwatch_dashboard" "soar" {
  count          = var.enable_grafana ? 1 : 0
  dashboard_name = "${var.environment}-soar-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric"
        properties = {
          metrics = [
            ["AWS/ECS", "CPUUtilization", { stat = "Average" }],
            [".", "MemoryUtilization", { stat = "Average" }],
            ["AWS/Lambda", "Invocations", { stat = "Sum" }],
            [".", "Duration", { stat = "Average" }],
            [".", "Errors", { stat = "Sum" }],
            ["AWS/RDS", "CPUUtilization", { stat = "Average" }],
            [".", "DatabaseConnections", { stat = "Average" }]
          ]
          period = 300
          stat   = "Average"
          region = var.aws_region
          title  = "SOAR System Metrics"
        }
      },
      {
        type = "log"
        properties = {
          query  = "fields @timestamp, @message | stats count() by ispection_result"
          region = var.aws_region
          title  = "Event Processing Summary"
        }
      },
      {
        type = "metric"
        properties = {
          metrics = [
            ["AWS/SQS", "ApproximateNumberOfMessagesVisible"],
            [".", "NumberOfMessagesSent"],
            [".", "NumberOfMessagesReceived"]
          ]
          period = 60
          stat   = "Average"
          region = var.aws_region
          title  = "SQS Queue Metrics"
        }
      }
    ]
  })
}

# CloudWatch Alarm for Lambda Errors
resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  count               = var.enable_grafana ? 1 : 0
  alarm_name          = "${var.environment}-lambda-error-alarm"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = "1"
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = "60"
  statistic           = "Sum"
  threshold           = "1"
  alarm_description   = "This metric monitors for Lambda errors."
  alarm_actions       = [try(data.terraform_remote_state.soar.outputs.sns_topic_arn, "")]

  tags = {
    Name        = "${var.environment}-lambda-errors"
    Environment = var.environment
  }
}

# CloudWatch Alarm for Database Connection Pool
resource "aws_cloudwatch_metric_alarm" "db_connections" {
  count               = var.enable_grafana ? 1 : 0
  alarm_name          = "${var.environment}-db-connections"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = "50"
  alarm_description   = "This metric monitors for high database connections."
  alarm_actions       = [try(data.terraform_remote_state.soar.outputs.sns_topic_arn, "")]

  tags = {
    Name        = "${var.environment}-db-connections"
    Environment = var.environment
  }
}

# CloudWatch Alarm for ECS CPU
resource "aws_cloudwatch_metric_alarm" "ecs_cpu" {
  count               = var.enable_grafana ? 1 : 0
  alarm_name          = "${var.environment}-ecs-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 300
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors for high ECS CPU utilization."
  alarm_actions       = [try(data.terraform_remote_state.soar.outputs.sns_topic_arn, "")]

  tags = {
    Name        = "${var.environment}-ecs-cpu"
    Environment = var.environment
  }
}

# SNS Topic for Grafana Infrastructure Alerts
resource "aws_sns_topic" "grafana_alerts" {
  count = var.enable_grafana ? 1 : 0
  name  = "${var.environment}-grafana-alerts"

  tags = {
    Name        = "${var.environment}-grafana-alerts"
    Environment = var.environment
  }
}

# Optional Email Subscription for Grafana Alerts
resource "aws_sns_topic_subscription" "grafana_email" {
  count     = var.enable_grafana && var.alert_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.grafana_alerts[0].arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Grafana Instance Status Check Alarm
resource "aws_cloudwatch_metric_alarm" "grafana_status_check" {
  count               = var.enable_grafana ? 1 : 0
  alarm_name          = "${var.environment}-grafana-status-check-failed"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "StatusCheckFailed"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  alarm_description   = "Grafana instance status check failed - VPN access may be unavailable"
  alarm_actions       = [aws_sns_topic.grafana_alerts[0].arn]
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = aws_instance.grafana[0].id
  }

  tags = {
    Name        = "${var.environment}-grafana-status-check"
    Environment = var.environment
  }

  depends_on = [aws_instance.grafana[0], aws_sns_topic.grafana_alerts]
}

# Grafana Instance CPU High Alarm
resource "aws_cloudwatch_metric_alarm" "grafana_cpu_high" {
  count               = var.enable_grafana ? 1 : 0
  alarm_name          = "${var.environment}-grafana-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Grafana instance CPU utilization is high"
  alarm_actions       = [aws_sns_topic.grafana_alerts[0].arn]
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = aws_instance.grafana[0].id
  }

  tags = {
    Name        = "${var.environment}-grafana-cpu-high"
    Environment = var.environment
  }

  depends_on = [aws_instance.grafana[0], aws_sns_topic.grafana_alerts]
}

# Grafana Instance Memory Warning (via custom CloudWatch agent)
resource "aws_cloudwatch_metric_alarm" "grafana_memory_low" {
  count               = var.enable_grafana ? 1 : 0
  alarm_name          = "${var.environment}-grafana-memory-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "MemoryUtilization"
  namespace           = "CWAgent"
  period              = 300
  statistic           = "Average"
  threshold           = 20
  alarm_description   = "Grafana instance available memory is low"
  alarm_actions       = [aws_sns_topic.grafana_alerts[0].arn]
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = aws_instance.grafana[0].id
  }

  tags = {
    Name        = "${var.environment}-grafana-memory-low"
    Environment = var.environment
  }

  depends_on = [aws_instance.grafana[0]]
}

# Random password for Grafana admin
resource "random_password" "grafana_admin" {
  length  = 16
  special = true
}

#Data sources
# Using pre-built Bitnami Grafana AMI (ami-012b4302dbe99a468) - Grafana 12.2.6
# No longer using custom Ubuntu AMI with user_data installation script
# Pre-built AMI has Grafana already installed and configured

data "terraform_remote_state" "lambda" {
  backend = "local"

  config = {
    path = "../lambda/terraform.tfstate"
  }
}

data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "${path.module}/../vpc/terraform.tfstate"
  }
}

data "terraform_remote_state" "iam" {
  backend = "local"
  config = {
    path = "${path.module}/../iam/terraform.tfstate"
  }
}

data "terraform_remote_state" "soar" {
  backend = "local"
  config = {
    path = "${path.module}/../soar/terraform.tfstate"
  }
}

data "terraform_remote_state" "gateway" {
  backend = "local"
  config = {
    path = "${path.module}/../gateway/terraform.tfstate"
  }
}




