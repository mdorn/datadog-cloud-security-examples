# Scenario 02: the same app, built and scanned in GitHub Actions, pushed to ECR and run on
# ECS (EC2 launch type) behind a public ALB. Off by default; set enable_ecs = true.
# See scenarios/ecs/ and docs/misconfigurations.md (scenario 02).
module "ecs" {
  source = "./scenarios/ecs"
  count  = var.enable_ecs ? 1 : 0

  name_prefix                          = "${local.name_prefix}-ecs"
  region                               = var.region
  vpc_id                               = aws_vpc.lab.id
  public_subnet_ids                    = [aws_subnet.public.id, aws_subnet.public_b.id]
  ingress_cidrs                        = var.ingress_cidrs
  sensitive_bucket_arn                 = aws_s3_bucket.sensitive.arn
  instance_type                        = var.ecs_instance_type
  ami_name_pattern                     = var.ecs_ami_name_pattern
  github_repository                    = var.github_repository
  github_oidc_immutable_subject_prefix = var.github_oidc_immutable_subject_prefix
  datadog_api_key                      = var.datadog_api_key
  datadog_site                         = var.datadog_site
}
