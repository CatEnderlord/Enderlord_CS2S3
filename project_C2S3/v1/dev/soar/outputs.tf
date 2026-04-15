output "cluster_name" {
  value = aws_ecs_cluster.soar.name
}

output "cluster_arn" {
  value = aws_ecs_cluster.soar.arn
}

output "sqs_queue_url" {
  value = aws_sqs_queue.soar_events.url
}

output "sqs_queue_arn" {
  value = aws_sqs_queue.soar_events.arn
}

output "sns_topic_arn" {
  value = aws_sns_topic.soar_alerts.arn
}

output "cloudwatch_log_group" {
  value = aws_cloudwatch_log_group.soar_logs.name
}