variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "ops_email" {
  description = "Operations team email for SNS notifications"
  type        = string
  default     = "ops@example.com"
}

variable "lambda_error_recipients" {
  description = "Email addresses to receive Lambda error notifications"
  type        = list(string)
  default     = []
}

variable "ip_blocking_recipients" {
  description = "Email addresses to receive IP blocking event notifications"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Project     = "SOAR"
    Environment = "dev"
    ManagedBy   = "Terraform"
  }
}
