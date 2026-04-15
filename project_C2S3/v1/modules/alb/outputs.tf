output "alb_id" {
  value = aws_lb.main.id
}

output "alb_arn" {
  value = aws_lb.main.arn
}

output "alb_dns_name" {
  value = aws_lb.main.dns_name
}

output "target_group_arns" {
  value = aws_lb_target_group.main[*].arn
}

output "listener_arn" {
  value = aws_lb_listener.http.arn
}
