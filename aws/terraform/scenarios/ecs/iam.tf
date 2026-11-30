# ---------------------------------------------------------------------------
# Container instance role (ECS agent + SSM shell)
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "instance" {
  name               = "${var.name_prefix}-instance-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "instance_ecs" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEC2ContainerServiceforEC2Role"
}

resource "aws_iam_role_policy_attachment" "instance_ssm" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "instance" {
  name = "${var.name_prefix}-instance-profile"
  role = aws_iam_role.instance.name
  tags = local.tags
}

# ---------------------------------------------------------------------------
# Task roles
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# Execution role: pulls images from ECR, writes logs, reads the Datadog API key secret.
resource "aws_iam_role" "execution" {
  name               = "${var.name_prefix}-task-execution-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# App task role.
resource "aws_iam_role" "app_task" {
  name               = "${var.name_prefix}-app-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
  tags               = local.tags
}

# INTENTIONAL: the public web task can read the sensitive bucket it never uses.
# Edge from "compromised public container" to "sensitive data" in the attack path.
data "aws_iam_policy_document" "app_read_sensitive_bucket" {
  statement {
    sid       = "ListSensitiveBucket"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [var.sensitive_bucket_arn]
  }

  statement {
    sid       = "ReadSensitiveObjects"
    actions   = ["s3:GetObject"]
    resources = ["${var.sensitive_bucket_arn}/*"]
  }
}

resource "aws_iam_role_policy" "app_read_sensitive_bucket" {
  name   = "read-sensitive-bucket"
  role   = aws_iam_role.app_task.id
  policy = data.aws_iam_policy_document.app_read_sensitive_bucket.json
}
