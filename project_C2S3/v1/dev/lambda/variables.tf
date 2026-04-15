variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 60
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "innovatech"
}

variable "db_username" {
  description = "Database username"
  type        = string
  sensitive   = true
  default     = "postgres"
}