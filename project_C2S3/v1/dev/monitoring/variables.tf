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

variable "vpc_cidr" {
  description = "Hub VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "vpn_pre_shared_key" {
  description = "VPN pre-shared key"
  type        = string
  sensitive   = true
  default     = "YourPreSharedKeyHere123!"
}

variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "soar-cluster"
}
