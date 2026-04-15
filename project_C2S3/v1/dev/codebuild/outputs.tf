output "codebuild_project_name" {
  value       = aws_codebuild_project.soar_docker_build.name
  description = "Name of the CodeBuild project"
}

output "codebuild_project_arn" {
  value       = aws_codebuild_project.soar_docker_build.arn
  description = "ARN of the CodeBuild project"
}

output "codebuild_role_arn" {
  value       = aws_iam_role.codebuild_role.arn
  description = "ARN of the CodeBuild IAM role"
}
