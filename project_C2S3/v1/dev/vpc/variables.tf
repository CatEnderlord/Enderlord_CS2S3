variable "vpc_cidr" {
  description = "CIDR block for Hub VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "soar_vpc_cidr" {
  description = "CIDR block for SOAR spoke VPC"
  type        = string
  default     = "10.1.0.0/16"
}

variable "monitoring_vpc_cidr" {
  description = "CIDR block for monitoring spoke VPC"
  type        = string
  default     = "10.2.0.0/16"
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "runner_instance_type" {
  description = "EC2 instance type for CI/CD runner"
  type        = string
  default     = "t3.medium"
}

variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "soar-cluster"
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

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.small"
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "innovatech"
}

variable "ecr_repo_names" {
  description = "ECR repository names"
  type        = list(string)
  default     = ["event-listener", "rule-engine"]
}

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway"
  type        = bool
  default     = true
}

variable "nat_gateway_type" {
  description = "NAT Gateway type"
  type        = string
  default     = "instance"
}

variable "on_prem_cidr" {
  description = "On-premises CIDR block"
  type        = string
  default     = "192.168.0.0/16"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "innovatech-costi-dev-2025"
}

variable "vpn_bgp_asn" {
  description = "VPN BGP ASN"
  type        = number
  default     = 65000
}

variable "vpn_pre_shared_key" {
  description = "VPN pre-shared key"
  type        = string
  sensitive   = true
  default     = "YourPreSharedKeyHere123!"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}
