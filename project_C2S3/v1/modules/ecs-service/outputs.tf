output "service_id" {
  value = aws_ecs_service.main.id
}

output "service_arn" {
  value = aws_ecs_service.main.arn
}

output "service_name" {
  value = aws_ecs_service.main.name
}
