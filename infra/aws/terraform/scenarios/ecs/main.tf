# Shared locals for scenario 02.
data "aws_default_tags" "current" {}

locals {
  service = "todo-app-ecs" # DD_SERVICE for the ECS deployment (EC2 stays "todo-app")

  # Resource tags override the provider default tag service = "todo-app".
  tags = { service = local.service, Scenario = "02-cicd-ecr-ecs" }

  # ASG instances and launch-template resources don't inherit provider default_tags.
  instance_tags = merge(data.aws_default_tags.current.tags, local.tags)
}
