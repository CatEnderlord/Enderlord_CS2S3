# Lambda function for email notification action
data "archive_file" "email_zip" {
  type        = "zip"
  source_dir  = "${path.module}/src/email_action"
  output_path = "${path.module}/lambda_email_action.zip"
}

resource "aws_lambda_function" "email_action" {
  filename            = data.archive_file.email_zip.output_path
  source_code_hash    = data.archive_file.email_zip.output_base64sha256
  function_name       = "${var.environment}-soar-email-action"
  role                = data.terraform_remote_state.iam.outputs.lambda_role_arn
  handler             = "handler.lambda_handler"
  runtime             = "python3.11"
  timeout             = var.lambda_timeout
  memory_size         = 256

  vpc_config {
    subnet_ids         = data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids
    security_group_ids = [data.terraform_remote_state.gateway.outputs.lambda_sg_id]
  }

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.user_notifications.arn
      LOG_LEVEL     = "INFO"
    }
  }

  tags = {
    Name = "${var.environment}-email-action"
  }

  depends_on = [data.terraform_remote_state.iam]
}

# Lambda function for IP blocking action
data "archive_file" "block_ip_zip" {
  type        = "zip"
  source_dir  = "${path.module}/src/block_ip_action"
  output_path = "${path.module}/lambda_block_ip_action.zip"
}

resource "aws_lambda_function" "block_ip_action" {
  filename            = data.archive_file.block_ip_zip.output_path
  source_code_hash    = data.archive_file.block_ip_zip.output_base64sha256
  function_name       = "${var.environment}-soar-block-ip-action"
  role                = data.terraform_remote_state.iam.outputs.lambda_role_arn
  handler             = "handler.lambda_handler"
  runtime             = "python3.11"
  timeout             = 60  # Increased from default to handle DB + NACL operations
  memory_size         = 256
  layers              = [aws_lambda_layer_version.psycopg2.arn]

  vpc_config {
    subnet_ids         = data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids
    security_group_ids = [data.terraform_remote_state.gateway.outputs.lambda_sg_id]
  }

  environment {
    variables = {
      DATABASE_HOST             = try(data.terraform_remote_state.database.outputs.rds_host, "")
      DB_NAME                   = var.db_name
      DB_USER                   = var.db_username
      SECRETS_ARN               = try(data.terraform_remote_state.database.outputs.secrets_arn, "")
      GRAFANA_SECURITY_GROUP_ID = try(data.terraform_remote_state.grafana.outputs.grafana_security_group_id, "")
      IP_BLOCKING_SNS_TOPIC     = data.terraform_remote_state.sns.outputs.ip_blocking_events_topic_arn
      LOG_LEVEL                 = "INFO"
      VPN_SUBNET_IDS            = join("|", try(data.terraform_remote_state.vpc.outputs.hub_public_subnet_ids, []))
    }
  }

  tags = {
    Name = "${var.environment}-block-ip-action"
  }

  depends_on = [data.terraform_remote_state.iam, aws_lambda_layer_version.psycopg2]
}

# SQS Event Source Mapping for rule engine -> Lambda actions
  # Removed: This caused the Lambda to competitively steal SQS messages from the rule-engine ECS task.
  # resource "aws_lambda_event_source_mapping" "soar_queue" {
  #   event_source_arn = data.terraform_remote_state.soar.outputs.sqs_queue_arn
  #   function_name    = aws_lambda_function.email_action.function_name
  #   batch_size       = 10
  #   enabled          = true
  # }
# CloudWatch Log Group for email action
resource "aws_cloudwatch_log_group" "email_action_logs" {
  name              = "/aws/lambda/${aws_lambda_function.email_action.function_name}"
  retention_in_days = 1

  tags = {
    Name = "email-action-logs"
  }
}

# CloudWatch Log Group for block IP action
resource "aws_cloudwatch_log_group" "block_ip_logs" {
  name              = "/aws/lambda/${aws_lambda_function.block_ip_action.function_name}"
  retention_in_days = 1

  tags = {
    Name = "block-ip-action-logs"
  }
}

# Lambda Function URL for block IP action (Grafana integration)
resource "aws_lambda_function_url" "block_ip_action_url" {
  function_name          = aws_lambda_function.block_ip_action.function_name
  authorization_type    = "AWS_IAM"
  cors {
    allow_origins = ["*"]
    allow_methods = ["POST"]
    allow_headers = ["Content-Type", "Authorization"]
    max_age       = 86400
  }

  depends_on = [aws_lambda_function.block_ip_action]
}

# Data sources
data "terraform_remote_state" "iam" {
  backend = "local"
  config = {
    path = "${path.module}/../iam/terraform.tfstate"
  }
}

data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "${path.module}/../vpc/terraform.tfstate"
  }
}

data "terraform_remote_state" "gateway" {
  backend = "local"
  config = {
    path = "${path.module}/../gateway/terraform.tfstate"
  }
}

data "terraform_remote_state" "soar" {
  backend = "local"
  config = {
    path = "${path.module}/../soar/terraform.tfstate"
  }
}

data "terraform_remote_state" "database" {
  backend = "local"
  config = {
    path = "${path.module}/../database/terraform.tfstate"
  }
}

data "terraform_remote_state" "grafana" {
  backend = "local"
  config = {
    path = "${path.module}/../grafana/terraform.tfstate"
  }
}

data "terraform_remote_state" "sns" {
  backend = "local"
  config = {
    path = "${path.module}/../sns/terraform.tfstate"
  }
}

resource "aws_sns_topic" "user_notifications" {
  name = "${var.environment}-user-notifications"
}
