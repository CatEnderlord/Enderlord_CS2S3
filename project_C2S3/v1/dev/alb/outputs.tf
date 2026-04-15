output "alb_dns_name" {
  value = module.alb.alb_dns_name
}

output "alb_arn" {
  value = module.alb.alb_arn
}

output "target_group_arns" {
  value = module.alb.target_group_arns
}

output "listener_arn" {
  value = module.alb.listener_arn
}