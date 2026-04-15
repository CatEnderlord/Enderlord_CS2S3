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
  description = "Database master username"
  type        = string
  sensitive   = true
  default     = "postgres"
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

variable "db_engine_version" {
  description = "Database engine version"
  type        = string
  default     = "15.3"
}

variable "db_subnet_ids" {
  description = "List of private subnet IDs for RDS. If not provided, will read from VPC remote state."
  type        = list(string)
  default     = null
}

variable "rds_security_group_id" {
  description = "Security group ID for RDS. If not provided, will read from gateway remote state."
  type        = string
  default     = null
}