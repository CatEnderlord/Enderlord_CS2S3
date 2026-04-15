variable "environment" {
  description = "Environment name"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "security_group_id" {
  description = "Security group ID for the ALB"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for the ALB"
  type        = list(string)
}

variable "target_group_configs" {
  description = "Target group configurations"
  type = list(object({
    name                = string
    port                = number
    health_check_path   = string
  }))
  default = [
    {
      name                = "grafana"
      port                = 3000
      health_check_path   = "/api/health"
    }
  ]
}
