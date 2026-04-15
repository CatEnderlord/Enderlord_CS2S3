# ECR Repositories for SOAR components
resource "aws_ecr_repository" "soar_components" {
  for_each = toset(var.ecr_repo_names)

  name                 = each.value
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = "${var.environment}-${each.value}"
  }
}

# Lifecycle policies for ECR repositories
resource "aws_ecr_lifecycle_policy" "soar_components" {
  for_each = aws_ecr_repository.soar_components

  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Delete untagged images older than 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

# Repository URLs for later use
output "ecr_repository_urls" {
  value = {
    for name, repo in aws_ecr_repository.soar_components : name => repo.repository_url
  }
}
