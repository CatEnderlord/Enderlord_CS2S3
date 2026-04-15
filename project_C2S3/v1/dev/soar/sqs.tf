# Dead Letter Queue for failed messages
resource "aws_sqs_queue" "soar_events_dlq" {
  name                       = "${var.environment}-soar-events-dlq"
  message_retention_seconds  = 1209600  # 14 days
  
  tags = {
    Name = "${var.environment}-soar-events-dlq"
  }
}

# SQS Queue for SOAR Events
resource "aws_sqs_queue" "soar_events" {
  name                       = "${var.environment}-soar-events"
  delay_seconds              = 0
  max_message_size           = 262144
  message_retention_seconds  = 86400  # 1 day
  receive_wait_time_seconds  = 20
  visibility_timeout_seconds = 300
  
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.soar_events_dlq.arn
    maxReceiveCount     = 3
  })

  tags = {
    Name = "${var.environment}-soar-events-queue"
  }
}

# SNS Topic for SOAR Alerts
resource "aws_sns_topic" "soar_alerts" {
  name = "${var.environment}-soar-alerts"

  tags = {
    Name = "${var.environment}-soar-alerts-topic"
  }
}

# SNS Subscription for email notifications
resource "aws_sns_topic_subscription" "soar_alerts_email" {
  topic_arn = aws_sns_topic.soar_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email

  # Email subscriptions require manual confirmation
}

# SQS Policy to allow SOAR services to send/receive messages
resource "aws_sqs_queue_policy" "soar_events" {
  queue_url = aws_sqs_queue.soar_events.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "*"
        }
        Action = [
          "sqs:SendMessage",
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes"
        ]
        Resource = aws_sqs_queue.soar_events.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = [
              try(data.terraform_remote_state.iam.outputs.ecs_task_role_arn, ""),
              try(data.terraform_remote_state.iam.outputs.lambda_role_arn, "")
            ]
          }
        }
      }
    ]
  })
}

# EventBridge Rule to trigger SOAR on events
resource "aws_cloudwatch_event_rule" "soar_trigger" {
  name        = "${var.environment}-soar-trigger"
  description = "Trigger SOAR processing on security events"

  # This can be modified to match specific event patterns
  event_pattern = jsonencode({
    source      = ["aws.ec2", "aws.iam", "custom.security"]
    detail-type = ["AWS API Call via CloudTrail", "Security Finding", "Custom Event"]
  })

  tags = {
    Name = "${var.environment}-soar-trigger"
  }
}

# EventBridge Target - Send to SQS queue
resource "aws_cloudwatch_event_target" "soar_queue" {
  rule     = aws_cloudwatch_event_rule.soar_trigger.name
  arn      = aws_sqs_queue.soar_events.arn
  role_arn = aws_iam_role.eventbridge_role.arn
}

# IAM Role for EventBridge
resource "aws_iam_role" "eventbridge_role" {
  name = "${var.environment}-eventbridge-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "events.amazonaws.com"
      }
    }]
  })
}

# IAM Policy for EventBridge to send to SQS
resource "aws_iam_role_policy" "eventbridge_sqs" {
  name = "${var.environment}-eventbridge-sqs-policy"
  role = aws_iam_role.eventbridge_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "sqs:SendMessage"
      ]
      Resource = aws_sqs_queue.soar_events.arn
    }]
  })
}

# CloudWatch Alarm for DLQ messages
resource "aws_cloudwatch_metric_alarm" "dlq_messages" {
  alarm_name          = "${var.environment}-soar-dlq-messages"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = "300"
  statistic           = "Average"
  threshold           = "0"
  alarm_description   = "Alert when messages appear in DLQ"
  alarm_actions       = [aws_sns_topic.soar_alerts.arn]
  
  dimensions = {
    QueueName = aws_sqs_queue.soar_events_dlq.name
  }
}
