resource "aws_lb" "main" {
  name               = "${var.environment}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.security_group_id]
  subnets            = var.subnet_ids

  enable_deletion_protection = false

  tags = {
    Name = "${var.environment}-alb"
  }
}

resource "aws_lb_target_group" "main" {
  count           = length(var.target_group_configs)
  name            = "${var.environment}-tg-${count.index}"
  port            = var.target_group_configs[count.index].port
  protocol        = "HTTP"
  vpc_id          = var.vpc_id
  target_type     = "ip"
  health_check {
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 3
    interval            = 30
    path                = var.target_group_configs[count.index].health_check_path
    matcher             = "200"
  }

  tags = {
    Name = var.target_group_configs[count.index].name
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main[0].arn
  }
}
