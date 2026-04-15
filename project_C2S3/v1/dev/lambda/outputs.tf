output "email_action_arn" {
  value = aws_lambda_function.email_action.arn
}

output "block_ip_action_arn" {
  value = aws_lambda_function.block_ip_action.arn
}

output "email_action_function_name" {
  value = aws_lambda_function.email_action.function_name
}

output "block_ip_action_function_name" {
  value = aws_lambda_function.block_ip_action.function_name
}

output "block_ip_lambda_arn" {
  description = "The ARN of the block IP Lambda function"
  value       = aws_lambda_function.block_ip_action.arn
}

output "sns_topic_arn" {
  description = "The ARN of the SNS topic for user notifications"
  value       = aws_sns_topic.user_notifications.arn
}

output "block_ip_action_url" {
  description = "Function URL for block-ip-action Lambda (Grafana integration)"
  value       = aws_lambda_function_url.block_ip_action_url.function_url
}