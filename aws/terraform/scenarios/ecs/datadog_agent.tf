# ---------------------------------------------------------------------------
# Datadog Agent as an ECS daemon (one per container instance).
# Same feature set as the scenario 01 host Agent: APM (UDS) for todo-app-ecs, Remote
# Configuration (App and API Protection), Workload Protection, misconfigurations,
# vulnerabilities (host + container image SBOM) and runtime package prioritization.
# Settings follow the Datadog "ECS EC2" setup pages for Workload Protection / Cloud Security.
# ---------------------------------------------------------------------------

# API key in Secrets Manager, injected by the execution role (not a plain env var in the
# task definition). It is still in Terraform state, like the scenario 01 user data.
resource "aws_secretsmanager_secret" "dd_api_key" {
  name                    = "${var.name_prefix}/datadog-api-key"
  recovery_window_in_days = 0 # lab only: delete immediately on destroy
  # INTENTIONAL: AWS-managed key, no customer KMS key -> CSPM "Secrets Manager secret not encrypted with a CMK"
  tags = local.tags
}

resource "aws_secretsmanager_secret_version" "dd_api_key" {
  secret_id     = aws_secretsmanager_secret.dd_api_key.id
  secret_string = var.datadog_api_key
}

data "aws_iam_policy_document" "execution_read_dd_secret" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.dd_api_key.arn]
  }
}

resource "aws_iam_role_policy" "execution_read_dd_secret" {
  name   = "read-datadog-api-key"
  role   = aws_iam_role.execution.id
  policy = data.aws_iam_policy_document.execution_read_dd_secret.json
}

resource "aws_cloudwatch_log_group" "agent" {
  name              = "/ecs/${var.name_prefix}/datadog-agent"
  retention_in_days = 7
  tags              = local.tags
}

locals {
  # host path -> container path; read-only unless noted
  agent_volumes = {
    docker_sock  = { host = "/var/run/docker.sock", container = "/var/run/docker.sock", ro = true }
    proc         = { host = "/proc/", container = "/host/proc/", ro = true }
    cgroup       = { host = "/sys/fs/cgroup/", container = "/host/sys/fs/cgroup", ro = true }
    passwd       = { host = "/etc/passwd", container = "/etc/passwd", ro = true }
    os_release   = { host = "/etc/os-release", container = "/host/etc/os-release", ro = true }
    kernel_debug = { host = "/sys/kernel/debug", container = "/sys/kernel/debug", ro = false }
    root         = { host = "/", container = "/host/root", ro = true }
    dd-sockets   = { host = "/var/run/datadog", container = "/var/run/datadog", ro = false } # APM/DogStatsD sockets shared with the app
  }

  agent_env = {
    DD_SITE = var.datadog_site
    DD_TAGS = "env:attack-path-lab project:dd-attack-path-lab"

    # APM + DogStatsD over Unix sockets in the shared /var/run/datadog
    DD_APM_ENABLED                  = "true"
    DD_APM_RECEIVER_SOCKET          = "/var/run/datadog/apm.socket"
    DD_DOGSTATSD_SOCKET             = "/var/run/datadog/dsd.socket"
    DD_REMOTE_CONFIGURATION_ENABLED = "true" # App and API Protection / Workload Protection rules

    DD_PROCESS_CONFIG_PROCESS_COLLECTION_ENABLED = "true"

    # Workload Protection
    DD_SYSTEM_PROBE_ENABLED                                 = "true"
    DD_RUNTIME_SECURITY_CONFIG_ENABLED                      = "true"
    DD_RUNTIME_SECURITY_CONFIG_REMOTE_CONFIGURATION_ENABLED = "true"

    # Misconfigurations
    DD_COMPLIANCE_CONFIG_ENABLED                 = "true"
    DD_COMPLIANCE_CONFIG_HOST_BENCHMARKS_ENABLED = "true"

    # Vulnerabilities (host + container images) and runtime package prioritization (7.79+)
    DD_SBOM_ENABLED                  = "true"
    DD_SBOM_CONTAINER_IMAGE_ENABLED  = "true"
    DD_SBOM_HOST_ENABLED             = "true"
    DD_CONTAINER_IMAGE_ENABLED       = "true"
    DD_SBOM_ENRICHMENT_USAGE_ENABLED = "true"
  }
}

resource "aws_ecs_task_definition" "datadog_agent" {
  family                   = "${var.name_prefix}-datadog-agent"
  requires_compatibilities = ["EC2"]
  network_mode             = "bridge"
  pid_mode                 = "host" # process visibility for Workload Protection
  execution_role_arn       = aws_iam_role.execution.arn

  container_definitions = jsonencode([
    {
      name      = "datadog-agent"
      image     = "public.ecr.aws/datadog/agent:7"
      essential = true
      memory    = 768 # SBOM generation needs headroom

      environment = [for k, v in local.agent_env : { name = k, value = v }]
      secrets     = [{ name = "DD_API_KEY", valueFrom = aws_secretsmanager_secret.dd_api_key.arn }]

      mountPoints = [for name, v in local.agent_volumes : {
        sourceVolume  = name
        containerPath = v.container
        readOnly      = v.ro
      }]

      linuxParameters = {
        capabilities = {
          add  = ["SYS_ADMIN", "SYS_RESOURCE", "SYS_PTRACE", "NET_ADMIN", "NET_BROADCAST", "NET_RAW", "IPC_LOCK", "CHOWN"]
          drop = []
        }
      }

      # ECS stores these as empty lists; declaring them avoids a perpetual replace on every plan.
      portMappings   = []
      systemControls = []
      volumesFrom    = []

      healthCheck = {
        command     = ["CMD-SHELL", "agent health"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.agent.name
          awslogs-region        = var.region
          awslogs-stream-prefix = "agent"
        }
      }
    }
  ])

  dynamic "volume" {
    for_each = local.agent_volumes
    content {
      name      = volume.key
      host_path = volume.value.host
    }
  }

  tags = local.tags
}

resource "aws_ecs_service" "datadog_agent" {
  name                = "datadog-agent"
  cluster             = aws_ecs_cluster.this.id
  task_definition     = aws_ecs_task_definition.datadog_agent.arn
  launch_type         = "EC2"
  scheduling_strategy = "DAEMON"

  # A daemon replaces its task in place on each instance.
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  tags       = local.tags
  depends_on = [aws_iam_role_policy.execution_read_dd_secret, aws_secretsmanager_secret_version.dd_api_key]
}
