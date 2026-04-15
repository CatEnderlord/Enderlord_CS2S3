variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "ecr_repo_names" {
  description = "ECR repository names"
  type        = list(string)
  default     = ["event-listener", "rule-engine"]
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "monitoring_vpc_cidr" {
  description = "Monitoring VPC CIDR block"
  type        = string
  default     = "10.2.0.0/16"
}