# ALB Main configuration
module "alb" {
  source = "../../modules/alb"

  environment        = var.environment
  vpc_id             = try(data.terraform_remote_state.vpc.outputs.hub_vpc_id, "vpc-12345678")
  security_group_id  = try(data.terraform_remote_state.gateway.outputs.alb_sg_id, "sg-12345678")
  subnet_ids         = try(data.terraform_remote_state.vpc.outputs.hub_public_subnet_ids, ["subnet-12345678"])

  target_group_configs = [
    {
      name                = "soar-listener"
      port                = 8000
      health_check_path   = "/health"
    },
    {
      name                = "soar-engine"
      port                = 8001
      health_check_path   = "/health"
    }
  ]
}

# Rules for listener routing - this is a simple setup, expand as needed
resource "aws_lb_listener_rule" "soar_listener" {
  listener_arn = module.alb.listener_arn
  priority     = 1

  action {
    type             = "forward"
    target_group_arn = module.alb.target_group_arns[0]
  }

  condition {
    path_pattern {
      values = ["/listener*"]
    }
  }
}

resource "aws_lb_listener_rule" "grafana_alert" {
  listener_arn = module.alb.listener_arn
  priority     = 3

  action {
    type             = "forward"
    target_group_arn = module.alb.target_group_arns[0]
  }

  condition {
    path_pattern {
      values = ["/listener/grafana-alert"]
    }
  }
}

resource "aws_lb_listener_rule" "soar_engine" {
  listener_arn = module.alb.listener_arn
  priority     = 2

  action {
    type             = "forward"
    target_group_arn = module.alb.target_group_arns[1]
  }

  condition {
    path_pattern {
      values = ["/engine*"]
    }
  }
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
