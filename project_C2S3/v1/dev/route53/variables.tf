variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "public_domain_name" {
  description = "Public domain name for Route53 (e.g., enderinnovatech.com)"
  type        = string
  default     = "enderinnovatech.com"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.small"
}

variable "vpc_cidr" {
  description = "Hub VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}
