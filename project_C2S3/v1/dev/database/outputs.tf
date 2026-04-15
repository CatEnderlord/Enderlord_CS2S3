# Output the created RDS instance endpoint
output "rds_endpoint" {
  value = try(aws_db_instance.main[0].endpoint, "")
}

output "rds_host" {
  value = try(split(":", aws_db_instance.main[0].endpoint)[0], "")
}

output "db_name" {
  value = try(aws_db_instance.main[0].db_name, var.db_name)
}

output "secrets_arn" {
  value = aws_secretsmanager_secret.db_credentials.arn
}

output "secrets_version_id" {
  value = aws_secretsmanager_secret_version.db_credentials.version_id
}