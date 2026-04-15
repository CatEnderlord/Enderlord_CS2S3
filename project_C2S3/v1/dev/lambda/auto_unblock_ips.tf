# Auto-Unblock Lambda Trigger for IP Blocking System
# Runs every 30 minutes to check for expired IP blocks

# KMS Key for encrypting CloudWatch Logs
resource "aws_kms_key" "cloudwatch_logs_key" {
  description             = "KMS key for encrypting CloudWatch Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name        = "${var.environment}-cloudwatch-logs-key"
    Environment = var.environment
  }
}

resource "aws_kms_alias" "cloudwatch_logs_key_alias" {
  name          = "alias/${var.environment}-cloudwatch-logs"
  target_key_id = aws_kms_key.cloudwatch_logs_key.key_id
}

# Allow CloudWatch Logs to use the KMS key
resource "aws_kms_key_policy" "cloudwatch_logs_policy" {
  key_id = aws_kms_key.cloudwatch_logs_key.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs"
        Effect = "Allow"
        Principal = {
          Service = "logs.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:CreateGrant",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:*:${data.aws_caller_identity.current.account_id}:*"
          }
        }
      }
    ]
  })
}

# Data source to get current AWS account ID
data "aws_caller_identity" "current" {}

resource "aws_lambda_permission" "allow_cloudwatch" {
  statement_id  = "AllowExecutionFromCloudWatch"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auto_unblock_ips.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.auto_unblock_schedule.arn
}

resource "aws_cloudwatch_event_rule" "auto_unblock_schedule" {
  name                = "${var.environment}-auto-unblock-expired-ips"
  description         = "Trigger auto-unblock check for expired IP blocks every 30 minutes"
  schedule_expression = "rate(30 minutes)"

  tags = {
    Name        = "${var.environment}-auto-unblock-schedule"
    Environment = var.environment
  }
}

resource "aws_cloudwatch_event_target" "auto_unblock_lambda" {
  rule      = aws_cloudwatch_event_rule.auto_unblock_schedule.name
  target_id = "AutoUnblockIPsLambda"
  arn       = aws_lambda_function.auto_unblock_ips.arn

  retry_policy {
    maximum_retry_attempts       = 2
    maximum_event_age_in_seconds = 3600
  }

  dead_letter_config {
    arn = aws_sqs_queue.lambda_dlq.arn
  }
}

# Dead Letter Queue for failed lambda invocations
resource "aws_sqs_queue" "lambda_dlq" {
  name                       = "${var.environment}-auto-unblock-dlq"
  message_retention_seconds  = 1209600  # 14 days

  tags = {
    Name        = "${var.environment}-auto-unblock-dlq"
    Environment = var.environment
  }
}

# Auto-Unblock Lambda Function
resource "aws_lambda_function" "auto_unblock_ips" {
  filename         = data.archive_file.auto_unblock_zip.output_path
  function_name    = "${var.environment}-auto-unblock-ips"
  role             = data.terraform_remote_state.iam.outputs.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.11"
  timeout          = 60
  memory_size      = 256

  environment {
    variables = {
      LOG_LEVEL           = "INFO"
      ENVIRONMENT         = var.environment
    }
  }

  vpc_config {
    subnet_ids         = data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids
    security_group_ids = [data.terraform_remote_state.gateway.outputs.lambda_sg_id]
  }

  tags = {
    Name        = "${var.environment}-auto-unblock-ips"
    Environment = var.environment
  }
}

# Archive the auto-unblock Lambda code
data "archive_file" "auto_unblock_zip" {
  type        = "zip"
  source_file = "${path.module}/src/auto_unblock_ips/handler.py"
  output_path = "${path.module}/lambda_auto_unblock_ips.zip"
}

# CloudWatch Log Group for auto-unblock Lambda
resource "aws_cloudwatch_log_group" "auto_unblock_logs" {
  name              = "/aws/lambda/${aws_lambda_function.auto_unblock_ips.function_name}"
  retention_in_days = 1
  kms_key_id        = aws_kms_key.cloudwatch_logs_key.arn

  tags = {
    Name        = "${var.environment}-auto-unblock-logs"
    Environment = var.environment
  }

  depends_on = [aws_kms_key_policy.cloudwatch_logs_policy]
}

# CloudWatch Alarm for auto-unblock Lambda errors
resource "aws_cloudwatch_metric_alarm" "auto_unblock_errors" {
  alarm_name          = "${var.environment}-auto-unblock-errors"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Alert when auto-unblock Lambda has errors"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = aws_lambda_function.auto_unblock_ips.function_name
  }
}

# Lambda Function URL for auto-unblock IPs
resource "aws_lambda_function_url" "auto_unblock_ips_url" {
  function_name       = aws_lambda_function.auto_unblock_ips.function_name
  authorization_type  = "AWS_IAM"
  invoke_mode         = "BUFFERED"
  
  cors {
    allow_origins = ["*"]
    allow_methods = ["POST"]
    allow_headers = ["Content-Type", "Authorization"]
    max_age       = 86400
  }

  depends_on = [aws_lambda_function.auto_unblock_ips]
}

# ============================================================================
# Query and Unblock IPs Lambda - Removes IPs from Security Group after expiration
# ============================================================================

resource "aws_lambda_permission" "allow_cloudwatch_query_unblock" {
  statement_id  = "AllowExecutionFromCloudWatchQueryUnblock"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.query_and_unblock_ips.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.query_unblock_schedule.arn
}

resource "aws_cloudwatch_event_rule" "query_unblock_schedule" {
  name                = "${var.environment}-query-unblock-expired-ips"
  description         = "Query and physically unblock expired IPs from security groups every 30 minutes"
  schedule_expression = "rate(30 minutes)"

  tags = {
    Name        = "${var.environment}-query-unblock-schedule"
    Environment = var.environment
  }
}

resource "aws_cloudwatch_event_target" "query_unblock_lambda" {
  rule      = aws_cloudwatch_event_rule.query_unblock_schedule.name
  target_id = "QueryUnblockIPsLambda"
  arn       = aws_lambda_function.query_and_unblock_ips.arn

  retry_policy {
    maximum_retry_attempts       = 2
    maximum_event_age_in_seconds = 3600
  }

  dead_letter_config {
    arn = aws_sqs_queue.lambda_dlq.arn
  }
}

# Query and Unblock IPs Lambda Function
resource "aws_lambda_function" "query_and_unblock_ips" {
  filename         = data.archive_file.query_unblock_zip.output_path
  function_name    = "${var.environment}-query-unblock-ips"
  role             = data.terraform_remote_state.iam.outputs.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.11"
  timeout          = 120
  memory_size      = 512

  environment {
    variables = {
      LOG_LEVEL                    = "INFO"
      DATABASE_HOST                = try(data.terraform_remote_state.database.outputs.rds_host, "")
      DB_NAME                      = try(data.terraform_remote_state.database.outputs.db_name, "")
      SECRETS_ARN                  = try(data.terraform_remote_state.database.outputs.secrets_arn, "")
      GRAFANA_SECURITY_GROUP_ID    = try(data.terraform_remote_state.grafana.outputs.grafana_security_group_id, "")
    }
  }

  vpc_config {
    subnet_ids         = data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids
    security_group_ids = [data.terraform_remote_state.gateway.outputs.lambda_sg_id]
  }

  layers = try([aws_lambda_layer_version.psycopg2.arn], [])

  tags = {
    Name        = "${var.environment}-query-unblock-ips"
    Environment = var.environment
  }
}

# Archive the query and unblock Lambda code
data "archive_file" "query_unblock_zip" {
  type        = "zip"
  source_file = "${path.module}/src/query_unblock_ips/handler.py"
  output_path = "${path.module}/lambda_query_unblock_ips.zip"
}

# CloudWatch Log Group for query and unblock Lambda
resource "aws_cloudwatch_log_group" "query_unblock_logs" {
  name              = "/aws/lambda/${aws_lambda_function.query_and_unblock_ips.function_name}"
  retention_in_days = 1
  kms_key_id        = aws_kms_key.cloudwatch_logs_key.arn

  tags = {
    Name        = "${var.environment}-query-unblock-logs"
    Environment = var.environment
  }

  depends_on = [aws_kms_key_policy.cloudwatch_logs_policy]
}

# CloudWatch Alarm for query and unblock Lambda errors
resource "aws_cloudwatch_metric_alarm" "query_unblock_errors" {
  alarm_name          = "${var.environment}-query-unblock-errors"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Alert when query-unblock Lambda has errors"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = aws_lambda_function.query_and_unblock_ips.function_name
  }
}

# Lambda Function URL for query and unblock IPs
resource "aws_lambda_function_url" "query_unblock_ips_url" {
  function_name       = aws_lambda_function.query_and_unblock_ips.function_name
  authorization_type  = "AWS_IAM"
  invoke_mode         = "BUFFERED"
  
  cors {
    allow_origins = ["*"]
    allow_methods = ["POST"]
    allow_headers = ["Content-Type", "Authorization"]
    max_age       = 86400
  }

  depends_on = [aws_lambda_function.query_and_unblock_ips]
}

# Outputs
output "auto_unblock_lambda_arn" {
  value       = aws_lambda_function.auto_unblock_ips.arn
  description = "ARN of auto-unblock Lambda function"
}

output "auto_unblock_lambda_name" {
  value       = aws_lambda_function.auto_unblock_ips.function_name
  description = "Name of auto-unblock Lambda function"
}

output "query_unblock_lambda_arn" {
  value       = aws_lambda_function.query_and_unblock_ips.arn
  description = "ARN of query-unblock Lambda function"
}

output "query_unblock_lambda_name" {
  value       = aws_lambda_function.query_and_unblock_ips.function_name
  description = "Name of query-unblock Lambda function"
}

output "auto_unblock_lambda_url" {
  value       = aws_lambda_function_url.auto_unblock_ips_url.function_url
  description = "Function URL for auto-unblock Lambda"
}

output "query_unblock_lambda_url" {
  value       = aws_lambda_function_url.query_unblock_ips_url.function_url
  description = "Function URL for query-unblock Lambda"
}
