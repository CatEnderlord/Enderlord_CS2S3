output "ecs_task_execution_role_arn" {
  value = aws_iam_role.ecs_task_execution_role.arn
}

output "ecs_task_role_arn" {
  value = aws_iam_role.ecs_task_role.arn
}

output "lambda_role_arn" {
  value = aws_iam_role.lambda_role.arn
}

output "runner_role_arn" {
  value = aws_iam_role.runner_role.arn
}

output "runner_instance_profile_arn" {
  value = aws_iam_instance_profile.runner_profile.arn
}

output "runner_instance_profile_name" {
  description = "The name of the runner instance profile"
  value       = aws_iam_instance_profile.runner_profile.name
}

output "monitoring_instance_profile_name" {
  description = "The name of the monitoring instance profile"
  value       = aws_iam_instance_profile.monitoring_profile.name
}

output "fck_nat_role_arn" {
  value = aws_iam_role.fck_nat_role.arn
}

output "fck_nat_instance_profile_arn" {
  value = aws_iam_instance_profile.fck_nat_profile.arn
}

output "fck_nat_instance_profile_name" {
  value = aws_iam_instance_profile.fck_nat_profile.name
}
