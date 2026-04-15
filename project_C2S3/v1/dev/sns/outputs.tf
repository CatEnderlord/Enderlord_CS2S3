output "ip_blocking_events_topic_arn" {
  value       = aws_sns_topic.ip_blocking_events.arn
  description = "ARN of the IP blocking events SNS topic"
}

output "ip_blocking_events_topic_name" {
  value       = aws_sns_topic.ip_blocking_events.name
  description = "Name of the IP blocking events SNS topic"
}

output "lambda_errors_topic_arn" {
  value       = aws_sns_topic.lambda_errors.arn
  description = "ARN of the Lambda errors SNS topic"
}

output "lambda_errors_topic_name" {
  value       = aws_sns_topic.lambda_errors.name
  description = "Name of the Lambda errors SNS topic"
}

output "auto_unblock_events_topic_arn" {
  value       = aws_sns_topic.auto_unblock_events.arn
  description = "ARN of the auto-unblock events SNS topic"
}

output "auto_unblock_events_topic_name" {
  value       = aws_sns_topic.auto_unblock_events.name
  description = "Name of the auto-unblock events SNS topic"
}

output "dlq_messages_topic_arn" {
  value       = aws_sns_topic.dlq_messages.arn
  description = "ARN of the DLQ messages SNS topic"
}

output "dlq_messages_topic_name" {
  value       = aws_sns_topic.dlq_messages.name
  description = "Name of the DLQ messages SNS topic"
}
