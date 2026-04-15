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

variable "aws_account_id" {
  description = "AWS account ID"
  type        = string
  default     = "514554394765"
}

variable "ecr_repository_names" {
  description = "List of ECR repository names to push images to"
  type        = list(string)
  default     = ["event-listener", "rule-engine"]
}

variable "repository_branch" {
  description = "Repository branch to build from (for future GitHub integration)"
  type        = string
  default     = "main"
}

variable "soar_app_path" {
  description = "Path to soar-app directory relative to repo root"
  type        = string
  default     = "v1/soar-app"
}
