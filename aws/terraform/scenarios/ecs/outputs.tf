output "cluster_name" {
  value = aws_ecs_cluster.this.name
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "ecr_repository_name" {
  value = aws_ecr_repository.app.name
}

output "ami_name" {
  description = "The old ECS-optimized AMI actually picked."
  value       = data.aws_ami.ecs_old.name
}

output "app_url" {
  value = "http://${aws_lb.app.dns_name}"
}

output "service_name" {
  value = aws_ecs_service.app.name
}

output "task_family" {
  value = aws_ecs_task_definition.app.family
}

output "container_name" {
  value = local.service
}

output "github_actions_role_arn" {
  value = aws_iam_role.github_deploy.arn
}
