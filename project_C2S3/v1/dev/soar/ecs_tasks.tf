# ECS Cluster for SOAR
resource "aws_ecs_cluster" "soar" {
  name = var.ecs_cluster_name

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name = var.ecs_cluster_name
  }
}

resource "aws_ecs_cluster_capacity_providers" "soar" {
  cluster_name = aws_ecs_cluster.soar.name

  capacity_providers = ["FARGATE", "FARGATE_SPOT"]

  default_capacity_provider_strategy {
    base              = 1
    weight            = 100
    capacity_provider = "FARGATE"
  }
}

# CloudWatch Log Group for SOAR
resource "aws_cloudwatch_log_group" "soar_logs" {
  name              = "/ecs/soar"
  retention_in_days = 3

  tags = {
    Name = "soar-logs"
  }
}

# Security Group for SOAR ECS Tasks
resource "aws_security_group" "soar_ecs" {
  name_prefix = "soar-ecs-"
  description = "Security group for SOAR ECS tasks in SOAR VPC"
  vpc_id      = data.terraform_remote_state.vpc.outputs.soar_vpc_id

  ingress {
    description = "Allow ALB traffic on Event Listener port"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    security_groups = [data.terraform_remote_state.gateway.outputs.alb_sg_id]
  }

  ingress {
    description = "Allow ALB traffic on Rule Engine port"
    from_port   = 8001
    to_port     = 8001
    protocol    = "tcp"
    security_groups = [data.terraform_remote_state.gateway.outputs.alb_sg_id]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 65535
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "soar-ecs-sg"
  }
}

# Event Listener Task Definition
resource "aws_ecs_task_definition" "event_listener" {
  family                   = "event-listener"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"

  execution_role_arn = try(data.terraform_remote_state.iam.outputs.ecs_task_execution_role_arn, "")
  task_role_arn      = try(data.terraform_remote_state.iam.outputs.ecs_task_role_arn, "")

  container_definitions = jsonencode([
    {
      name      = "event-listener"
      image     = "${var.event_listener_image}:${var.event_listener_image_tag}"
      essential = true
      portMappings = [
        {
          containerPort = 8000
          protocol      = "tcp"
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.soar_logs.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "event-listener"
        }
      }
      environment = [
        {
          name  = "QUEUE_URL"
          value = aws_sqs_queue.soar_events.url
        },
        {
          name  = "LOG_LEVEL"
          value = "INFO"
        }
      ]
    }
  ])

  tags = {
    Name = "event-listener-task"
  }
}

# Rule Engine Task Definition
resource "aws_ecs_task_definition" "rule_engine" {
  family                   = "rule-engine"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"

  execution_role_arn = try(data.terraform_remote_state.iam.outputs.ecs_task_execution_role_arn, "")
  task_role_arn      = try(data.terraform_remote_state.iam.outputs.ecs_task_role_arn, "")

  container_definitions = jsonencode([
    {
      name      = "rule-engine"
      image     = "${var.rule_engine_image}:${var.rule_engine_image_tag}"
      essential = true
      portMappings = [
        {
          containerPort = 8001
          protocol      = "tcp"
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.soar_logs.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "rule-engine"
        }
      }
      environment = [
        {
          name  = "QUEUE_URL"
          value = aws_sqs_queue.soar_events.url
        },
        {
          name  = "SNS_TOPIC_ARN"
          value = aws_sns_topic.soar_alerts.arn
        },
        {
          name  = "BLOCK_IP_LAMBDA_NAME"
          value = "${var.environment}-soar-block-ip-action"
        },
        {
          name  = "LOG_LEVEL"
          value = "INFO"
        }
      ]
    }
  ])

  tags = {
    Name = "rule-engine-task"
  }
}

# ECS Service - Event Listener
resource "aws_ecs_service" "event_listener" {
  name            = "event-listener-service"
  cluster         = aws_ecs_cluster.soar.id
  task_definition = aws_ecs_task_definition.event_listener.arn
  desired_count   = var.event_listener_desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids
    security_groups  = [aws_security_group.soar_ecs.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = data.terraform_remote_state.alb.outputs.target_group_arns[0]
    container_name   = "event-listener"
    container_port   = 8000
  }

  tags = {
    Name = "event-listener-service"
  }

  depends_on = [data.terraform_remote_state.alb, aws_security_group.soar_ecs]
}

# ECS Service - Rule Engine
resource "aws_ecs_service" "rule_engine" {
  name            = "rule-engine-service"
  cluster         = aws_ecs_cluster.soar.id
  task_definition = aws_ecs_task_definition.rule_engine.arn
  desired_count   = var.rule_engine_desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = data.terraform_remote_state.vpc.outputs.soar_private_subnet_ids
    security_groups  = [aws_security_group.soar_ecs.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = data.terraform_remote_state.alb.outputs.target_group_arns[1]
    container_name   = "rule-engine"
    container_port   = 8001
  }

  tags = {
    Name = "rule-engine-service"
  }

  depends_on = [data.terraform_remote_state.alb, aws_security_group.soar_ecs]
}

# Data sources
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

data "terraform_remote_state" "iam" {
  backend = "local"
  config = {
    path = "${path.module}/../iam/terraform.tfstate"
  }
}

data "terraform_remote_state" "alb" {
  backend = "local"
  config = {
    path = "${path.module}/../alb/terraform.tfstate"
  }
}

data "aws_region" "current" {}
