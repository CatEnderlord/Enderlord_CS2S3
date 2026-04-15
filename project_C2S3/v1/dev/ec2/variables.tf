variable "runner_instance_type" {
  description = "EC2 instance type for CI/CD runner"
  type        = string
  default     = "t3.medium"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.small"
}

variable "db_engine" {
  description = "Database engine"
  type        = string
  default     = "postgres"
}