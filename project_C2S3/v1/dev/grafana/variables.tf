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

variable "enable_grafana" {
  description = "Enable Grafana deployment"
  type        = bool
  default     = true
}

variable "grafana_instance_type" {
  description = "Instance type for Grafana server"
  type        = string
  default     = "t3.small"
}

variable "grafana_log_retention" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 3
}

variable "monitoring_allowed_cidr" {
  description = "CIDR blocks allowed to access Grafana"
  type        = string
  default     = "10.0.0.0/8"
}

variable "vpn_bgp_asn" {
  description = "VPN BGP ASN"
  type        = number
  default     = 65000
}

variable "on_prem_cidr" {
  description = "On-premises CIDR block"
  type        = string
  default     = "192.168.0.0/16"
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key for Grafana provisioning"
  type        = string
  default     = "~/.ssh/id_rsa"
}

variable "alert_email" {
  description = "Email address for CloudWatch alerts (leave empty to skip email subscription)"
  type        = string
  default     = ""
}
