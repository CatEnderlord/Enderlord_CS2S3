variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "soar-cluster"
}

variable "event_listener_image" {
  description = "Event listener container image URI"
  type        = string
  default     = "514554394765.dkr.ecr.us-east-1.amazonaws.com/event-listener"   
}

variable "rule_engine_image" {
  description = "Rule engine container image URI"
  type        = string
  default     = "514554394765.dkr.ecr.us-east-1.amazonaws.com/rule-engine"
}

variable "event_listener_image_tag" {
  description = "Event listener image tag (e.g., 'latest', 'v8', 'v1')"
  type        = string
  default     = "latest"
}

variable "rule_engine_image_tag" {
  description = "Rule engine image tag (e.g., 'latest', 'v8', 'v1')"
  type        = string
  default     = "latest"
}

variable "event_listener_desired_count" {
  description = "Desired number of event listener tasks"
  type        = number
  default     = 2
}

variable "rule_engine_desired_count" {
  description = "Desired number of rule engine tasks"
  type        = number
  default     = 2
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "alert_email" {
  description = "Email address for security alerts"
  type        = string
  default     = "alerts@innovatech.com"
}
