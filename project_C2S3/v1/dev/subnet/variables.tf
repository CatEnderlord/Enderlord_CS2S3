variable "vpc_cidr" {
  description = "Hub VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "soar_vpc_cidr" {
  description = "SOAR VPC CIDR block"
  type        = string
  default     = "10.1.0.0/16"
}

variable "monitoring_vpc_cidr" {
  description = "Monitoring VPC CIDR block"
  type        = string
  default     = "10.2.0.0/16"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "db_engine" {
  description = "Database engine"
  type        = string
  default     = "postgres"
}

variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "soar-cluster"
}
