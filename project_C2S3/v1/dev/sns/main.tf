# SNS Topics for IP Blocking and Lambda Monitoring
# Provides notifications for successful/failed IP blocks and Lambda errors

# ============================================================================
# IP Blocking Events Topic
# ============================================================================

resource "aws_sns_topic" "ip_blocking_events" {
  name              = "${var.environment}-ip-blocking-events"
  display_name      = "IP Blocking Events"
  kms_master_key_id = "alias/aws/sns"

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-ip-blocking-events"
    }
  )
}

resource "aws_sns_topic_policy" "ip_blocking_policy" {
  arn = aws_sns_topic.ip_blocking_events.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = [
            "lambda.amazonaws.com",
            "events.amazonaws.com"
          ]
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.ip_blocking_events.arn
      }
    ]
  })
}

# Email subscriptions for IP blocking events
resource "aws_sns_topic_subscription" "ip_blocking_email" {
  count     = length(var.ip_blocking_recipients) > 0 ? length(var.ip_blocking_recipients) : 0
  topic_arn = aws_sns_topic.ip_blocking_events.arn
  protocol  = "email"
  endpoint  = var.ip_blocking_recipients[count.index]
}

# Default email subscription if no specific recipients provided
resource "aws_sns_topic_subscription" "ip_blocking_ops" {
  count     = length(var.ip_blocking_recipients) == 0 ? 1 : 0
  topic_arn = aws_sns_topic.ip_blocking_events.arn
  protocol  = "email"
  endpoint  = var.ops_email
}

# ============================================================================
# Lambda Error Events Topic
# ============================================================================

resource "aws_sns_topic" "lambda_errors" {
  name              = "${var.environment}-lambda-errors"
  display_name      = "Lambda Error Notifications"
  kms_master_key_id = "alias/aws/sns"

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-lambda-errors"
    }
  )
}

resource "aws_sns_topic_policy" "lambda_errors_policy" {
  arn = aws_sns_topic.lambda_errors.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = [
            "lambda.amazonaws.com",
            "events.amazonaws.com",
            "cloudwatch.amazonaws.com"
          ]
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.lambda_errors.arn
      }
    ]
  })
}

# Email subscriptions for Lambda errors
resource "aws_sns_topic_subscription" "lambda_errors_email" {
  count     = length(var.lambda_error_recipients) > 0 ? length(var.lambda_error_recipients) : 0
  topic_arn = aws_sns_topic.lambda_errors.arn
  protocol  = "email"
  endpoint  = var.lambda_error_recipients[count.index]
}

# Default email subscription if no specific recipients provided
resource "aws_sns_topic_subscription" "lambda_errors_ops" {
  count     = length(var.lambda_error_recipients) == 0 ? 1 : 0
  topic_arn = aws_sns_topic.lambda_errors.arn
  protocol  = "email"
  endpoint  = var.ops_email
}

# ============================================================================
# Auto-Unblock Events Topic
# ============================================================================

resource "aws_sns_topic" "auto_unblock_events" {
  name              = "${var.environment}-auto-unblock-events"
  display_name      = "IP Auto-Unblock Events"
  kms_master_key_id = "alias/aws/sns"

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-auto-unblock-events"
    }
  )
}

resource "aws_sns_topic_policy" "auto_unblock_policy" {
  arn = aws_sns_topic.auto_unblock_events.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = [
            "lambda.amazonaws.com",
            "events.amazonaws.com"
          ]
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.auto_unblock_events.arn
      }
    ]
  })
}

# Email subscriptions for auto-unblock events
resource "aws_sns_topic_subscription" "auto_unblock_email" {
  count     = length(var.ip_blocking_recipients) > 0 ? length(var.ip_blocking_recipients) : 0
  topic_arn = aws_sns_topic.auto_unblock_events.arn
  protocol  = "email"
  endpoint  = var.ip_blocking_recipients[count.index]
}

# Default email subscription for auto-unblock
resource "aws_sns_topic_subscription" "auto_unblock_ops" {
  count     = length(var.ip_blocking_recipients) == 0 ? 1 : 0
  topic_arn = aws_sns_topic.auto_unblock_events.arn
  protocol  = "email"
  endpoint  = var.ops_email
}

# ============================================================================
# Dead Letter Queue Topic
# ============================================================================

resource "aws_sns_topic" "dlq_messages" {
  name              = "${var.environment}-dlq-messages"
  display_name      = "DLQ Message Notifications"
  kms_master_key_id = "alias/aws/sns"

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-dlq-messages"
    }
  )
}

resource "aws_sns_topic_policy" "dlq_policy" {
  arn = aws_sns_topic.dlq_messages.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = [
            "lambda.amazonaws.com",
            "sqs.amazonaws.com",
            "events.amazonaws.com",
            "cloudwatch.amazonaws.com"
          ]
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.dlq_messages.arn
      }
    ]
  })
}

# Email subscriptions for DLQ messages
resource "aws_sns_topic_subscription" "dlq_email" {
  count     = length(var.lambda_error_recipients) > 0 ? length(var.lambda_error_recipients) : 0
  topic_arn = aws_sns_topic.dlq_messages.arn
  protocol  = "email"
  endpoint  = var.lambda_error_recipients[count.index]
}

# Default email subscription for DLQ
resource "aws_sns_topic_subscription" "dlq_ops" {
  count     = length(var.lambda_error_recipients) == 0 ? 1 : 0
  topic_arn = aws_sns_topic.dlq_messages.arn
  protocol  = "email"
  endpoint  = var.ops_email
}
