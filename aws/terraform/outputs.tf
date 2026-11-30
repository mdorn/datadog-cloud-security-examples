output "app_url" {
  description = "Public URL of the to-do app (allow ~5 min after apply for the Docker build)."
  value       = "http://${aws_instance.app.public_ip}"
}

output "instance_id" {
  value = aws_instance.app.id
}

output "instance_arn" {
  description = "Use with scripts/trigger_scan.sh for an on-demand Agentless scan."
  value       = aws_instance.app.arn
}

output "ami_id" {
  value = data.aws_ami.old_ubuntu.id
}

output "ami_name" {
  description = "The old AMI actually picked."
  value       = data.aws_ami.old_ubuntu.name
}

output "sensitive_bucket" {
  value = aws_s3_bucket.sensitive.id
}

output "sensitive_bucket_arn" {
  value = aws_s3_bucket.sensitive.arn
}

output "ssm_command" {
  description = "Open a shell on the instance."
  value       = "aws ssm start-session --region ${var.region} --target ${aws_instance.app.id}"
}

# ---------------------------------------------------------------------------
# Scenario 02 (enable_ecs = true)
# ---------------------------------------------------------------------------

output "ecs_cluster_name" {
  value = one(module.ecs[*].cluster_name)
}

output "ecr_repository_url" {
  value = one(module.ecs[*].ecr_repository_url)
}

output "ecs_ami_name" {
  description = "The old ECS-optimized AMI actually picked."
  value       = one(module.ecs[*].ami_name)
}

output "ecs_app_url" {
  description = "Public URL of todo-app-ecs (ALB). Serves 503 until the first pipeline run."
  value       = one(module.ecs[*].app_url)
}

output "ecs_service_name" {
  value = one(module.ecs[*].service_name)
}

output "ecs_task_family" {
  value = one(module.ecs[*].task_family)
}

output "ecs_container_name" {
  value = one(module.ecs[*].container_name)
}

output "ecr_repository_name" {
  value = one(module.ecs[*].ecr_repository_name)
}

output "github_actions_role_arn" {
  description = "Repo variable AWS_ROLE_ARN for .github/workflows/ecs-build-scan-deploy.yml (make gh-vars)."
  value       = one(module.ecs[*].github_actions_role_arn)
}

output "region" {
  value = var.region
}

output "datadog_site" {
  value = var.datadog_site
}
