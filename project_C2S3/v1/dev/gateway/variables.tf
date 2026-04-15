variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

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

variable "key_name" {
  description = "SSH key pair name for EC2 instance access (optional)"
  type        = string
  default     = null
}

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway"
  type        = bool
  default     = true
}

variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "soar-cluster"
}

variable "on_prem_cidr" {
  description = "On-premises CIDR block for VPN access"
  type        = string
  default     = "192.168.0.0/16"
}
