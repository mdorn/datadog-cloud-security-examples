# ---------------------------------------------------------------------------
# todo-app-ecs: the same image as scenario 01, built and pushed by GitHub Actions.
# Terraform creates the first task definition revision; the pipeline registers new
# revisions (new image tag) from the latest one, so edits here flow into the next deploy.
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${var.name_prefix}/todo-app"
  retention_in_days = 7
  # INTENTIONAL: no KMS key -> CSPM "CloudWatch log group not encrypted with KMS"
  tags = local.tags
}

resource "aws_ecs_task_definition" "app" {
  family                   = "${var.name_prefix}-todo-app"
  requires_compatibilities = ["EC2"]
  network_mode             = "bridge"
  task_role_arn            = aws_iam_role.app_task.arn
  execution_role_arn       = aws_iam_role.execution.arn

  container_definitions = jsonencode([
    {
      name      = local.service
      image     = "${aws_ecr_repository.app.repository_url}:latest"
      essential = true
      # Soft limit only, so a rolling deploy fits next to the Agent on a t3.small.
      memoryReservation = 256

      portMappings = [{ containerPort = 5000, hostPort = 0, protocol = "tcp" }]

      environment = [
        { name = "DD_SERVICE", value = local.service },
        { name = "DD_ENV", value = "attack-path-lab" },
        # APM over the Agent daemon's Unix socket (shared host dir, see datadog_agent.tf)
        { name = "DD_TRACE_AGENT_URL", value = "unix:///var/run/datadog/apm.socket" },
      ]

      mountPoints = [
        { sourceVolume = "dd-sockets", containerPath = "/var/run/datadog", readOnly = false },
        { sourceVolume = "todo-data", containerPath = "/data", readOnly = false },
      ]

      dockerLabels = {
        "com.datadoghq.tags.service" = local.service
        "com.datadoghq.tags.env"     = "attack-path-lab"
      }

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.app.name
          awslogs-region        = var.region
          awslogs-stream-prefix = "app"
        }
      }
    }
  ])

  volume {
    name      = "dd-sockets"
    host_path = "/var/run/datadog"
  }

  volume {
    name      = "todo-data"
    host_path = "/opt/todo-data"
  }

  tags = local.tags
}

resource "aws_ecs_service" "app" {
  name            = local.service
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.app.arn
  launch_type     = "EC2"
  desired_count   = 1

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200
  health_check_grace_period_seconds  = 60

  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = local.service
    container_port   = 5000
  }

  # Tasks fail to pull until the first pipeline run pushes an image; don't block apply on it.
  wait_for_steady_state = false

  # The pipeline owns the running revision; don't roll it back on the next terraform apply.
  lifecycle {
    ignore_changes = [task_definition]
  }

  tags       = local.tags
  depends_on = [aws_lb_listener.http]
}
