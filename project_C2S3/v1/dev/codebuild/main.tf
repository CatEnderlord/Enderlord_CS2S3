# Data source to get ECR repository URIs from ECR module
data "terraform_remote_state" "ecr" {
  backend = "local"
  config = {
    path = "${path.module}/../ecr/terraform.tfstate"
  }
}

# CodeBuild project for building and pushing Docker images
resource "aws_codebuild_project" "soar_docker_build" {
  name          = "${var.environment}-soar-docker-build"
  service_role  = aws_iam_role.codebuild_role.arn
  build_timeout = 60

  artifacts {
    type = "NO_ARTIFACTS"
  }

  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    # Enable containerized build to use Docker
    privileged_mode             = true

    # Environment variables for the build
    environment_variable {
      name  = "AWS_ACCOUNT_ID"
      value = var.aws_account_id
    }

    environment_variable {
      name  = "AWS_REGION"
      value = var.aws_region
    }

    environment_variable {
      name  = "SOAR_APP_PATH"
      value = var.soar_app_path
    }

    environment_variable {
      name  = "ENVIRONMENT"
      value = var.environment
    }
  }

  logs_config {
    cloudwatch_logs {
      group_name  = "/aws/codebuild/${var.environment}-soar-docker-build"
      stream_name = "build-log"
      status      = "ENABLED"
    }
  }

  # Use inline buildspec for Docker image builds
  source {
    type      = "NO_SOURCE"
    buildspec = file("${path.module}/buildspec.yml")
  }

  tags = {
    Name = "${var.environment}-soar-docker-build"
  }
}

# CloudWatch log group for CodeBuild
resource "aws_cloudwatch_log_group" "codebuild" {
  name              = "/aws/codebuild/${var.environment}-soar-docker-build"
  retention_in_days = 1

  tags = {
    Name = "${var.environment}-codebuild-logs"
  }
}

# Trigger CodeBuild after project is created
resource "null_resource" "trigger_build" {
  provisioner "local-exec" {
    command = "aws codebuild start-build --project-name ${aws_codebuild_project.soar_docker_build.name} --region ${var.aws_region}"
  }

  depends_on = [aws_codebuild_project.soar_docker_build]
}
