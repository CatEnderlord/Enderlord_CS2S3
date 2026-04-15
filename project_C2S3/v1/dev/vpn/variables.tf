
variable "project" {
  description = "Project name"
  type        = string
}

variable "client_cidr" {
  description = "CIDR block for the client VPN"
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs"
  type        = list(string)
}

variable "vpc_cidr" {
  description = "CIDR of the VPC"
  type        = string
}

variable "grafana_url" {
  description = "URL of the Grafana instance"
  type        = string
}
