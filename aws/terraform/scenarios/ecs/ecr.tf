resource "aws_ecr_repository" "app" {
  name         = "${var.name_prefix}-todo-app"
  force_delete = true # lab only: lets `terraform destroy` remove pushed images

  # INTENTIONAL: mutable tags (":latest" can be overwritten) -> CSPM "ECR tag immutability"
  image_tag_mutability = "MUTABLE"

  # INTENTIONAL: no ECR basic scan on push -> CSPM "ECR image scanning"
  # (Datadog scans the image in CI and in the registry instead)
  image_scanning_configuration {
    scan_on_push = false
  }

  tags = local.tags
}
