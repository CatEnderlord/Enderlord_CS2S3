output "ecr_repos" {
  value = {
    for name, repo in aws_ecr_repository.soar_components : name => {
      url    = repo.repository_url
      arn    = repo.arn
      registry_id = repo.registry_id
    }
  }
}

output "event_listener_url" {
  value = aws_ecr_repository.soar_components["event-listener"].repository_url
}

output "rule_engine_url" {
  value = aws_ecr_repository.soar_components["rule-engine"].repository_url
}