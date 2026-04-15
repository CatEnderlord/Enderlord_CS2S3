# General Configuration
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "project_name" {
  description = "Project name for resource naming and tagging"
  type        = string
  default     = "innovatech"
}

# VPC Configuration
variable "vpc_cidr" {
  description = "CIDR block for Hub VPC"
  type        = string
}

variable "soar_vpc_cidr" {
  description = "CIDR block for SOAR spoke VPC"
  type        = string
}

variable "monitoring_vpc_cidr" {
  description = "CIDR block for monitoring spoke VPC"
  type        = string
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
}

variable "on_prem_cidr" {
  description = "On-premises network CIDR block"
  type        = string
  default     = "192.168.0.0/16"
}

variable "client_cidr" {
  description = "CIDR block for VPN clients (will be assigned to connecting users)"
  type        = string
  default     = "172.31.0.0/16"
}

# Database Configuration
variable "db_name" {
  description = "Name of the RDS database"
  type        = string
  default     = "innovatech"
}

variable "db_username" {
  description = "Master username for RDS"
  type        = string
  default     = "admin"
  sensitive   = true
}

variable "db_instance_class" {
  description = "RDS instance type"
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

# NAT Configuration
variable "enable_nat_gateway" {
  description = "Enable NAT gateway for private subnets"
  type        = bool
  default     = true
}

variable "nat_gateway_type" {
  description = "Type of NAT: 'gateway' for AWS NAT Gateway or 'instance' for fck-nat EC2"
  type        = string
  default     = "instance"
}

# Container Configuration
variable "ecr_repo_names" {
  description = "ECR repository names"
  type        = list(string)
  default     = ["event-listener", "rule-engine"]
}

variable "ecs_cluster_name" {
  description = "ECS Cluster name for SOAR"
  type        = string
  default     = "soar-cluster"
}

variable "event_listener_image_tag" {
  description = "Event listener container image tag"
  type        = string
  default     = "latest"
}

variable "rule_engine_image_tag" {
  description = "Rule engine container image tag"
  type        = string
  default     = "latest"
}

variable "grafana_container_port" {
  description = "Grafana container port"
  type        = number
  default     = 3000
}

# Lambda Configuration
variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 60
}

# VPN Configuration
variable "vpn_bgp_asn" {
  description = "Customer Gateway BGP ASN"
  type        = string
  default     = "65000"
}

variable "vpn_pre_shared_key" {
  description = "VPN Pre-Shared Key"
  type        = string
  sensitive   = true
  default     = "YourPreSharedKeyHere123!"
}

# Runner Configuration
variable "runner_instance_type" {
  description = "EC2 instance type for CI/CD runner"
  type        = string
  default     = "t3.medium"
}

# Tags
variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Owner       = "DevOps"
    CostCenter  = "Engineering"
  }
}

# Email Notifications for Security Events
variable "ops_email" {
  description = "Operations email for security event notifications"
  type        = string
  default     = "ops@example.com"
}

variable "ip_blocking_recipients" {
  description = "Email recipients for IP blocking notifications"
  type        = list(string)
  default     = []
}

variable "lambda_error_recipients" {
  description = "Email recipients for Lambda function error notifications"
  type        = list(string)
  default     = []
}
