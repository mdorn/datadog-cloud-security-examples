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
