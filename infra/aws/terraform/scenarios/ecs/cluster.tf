resource "aws_ecs_cluster" "this" {
  name = "${var.name_prefix}-cluster"

  # INTENTIONAL: Container Insights off -> CSPM "ECS cluster Container Insights disabled"
  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  tags = local.tags
}

# INTENTIONAL: an old (deprecated) Amazon ECS-optimized Amazon Linux 2 AMI from 2023
# -> host vulnerability findings on the container instance
data "aws_ami" "ecs_old" {
  most_recent        = true
  owners             = ["amazon"]
  include_deprecated = true

  filter {
    name   = "name"
    values = [var.ami_name_pattern]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# Container instance SG. Inbound only from the ALB (rules in alb.tf).
resource "aws_security_group" "instance" {
  name        = "${var.name_prefix}-instance"
  description = "Lab ECS container instance"
  vpc_id      = var.vpc_id
  tags        = merge(local.tags, { Name = "${var.name_prefix}-instance" })
}

# INTENTIONAL: unrestricted egress (also needed for ECR, ECS, SSM and Datadog intake; no NAT/VPC endpoints)
resource "aws_vpc_security_group_egress_rule" "instance_all" {
  security_group_id = aws_security_group.instance.id
  description       = "All outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_launch_template" "ecs" {
  name_prefix   = "${var.name_prefix}-"
  image_id      = data.aws_ami.ecs_old.id
  instance_type = var.instance_type

  iam_instance_profile {
    arn = aws_iam_instance_profile.instance.arn
  }

  # INTENTIONAL: public IP on an internet-routed subnet
  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [aws_security_group.instance.id]
    delete_on_termination       = true
  }

  # INTENTIONAL: IMDSv1 allowed -> CSPM "EC2 should use IMDSv2"; hop limit 2 so containers reach IMDS
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "optional"
    http_put_response_hop_limit = 2
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size = 30
      volume_type = "gp3"
      # INTENTIONAL: unencrypted root volume -> CSPM "EBS volume not encrypted"
      encrypted             = false
      delete_on_termination = true
    }
  }

  user_data = base64encode(templatefile("${path.module}/templates/ecs_user_data.yaml.tftpl", {
    cluster_name = aws_ecs_cluster.this.name
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = merge(local.instance_tags, { Name = "${var.name_prefix}-container-instance" })
  }

  tag_specifications {
    resource_type = "volume"
    tags          = merge(local.instance_tags, { Name = "${var.name_prefix}-container-instance" })
  }

  tags = local.tags
}

resource "aws_autoscaling_group" "ecs" {
  name                = "${var.name_prefix}-asg"
  min_size            = 1
  max_size            = 1
  desired_capacity    = 1
  vpc_zone_identifier = [var.public_subnet_ids[0]]

  launch_template {
    id      = aws_launch_template.ecs.id
    version = aws_launch_template.ecs.latest_version
  }

  # Replace the instance when the launch template changes.
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 0
    }
  }

  dynamic "tag" {
    for_each = local.instance_tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  tag {
    key                 = "AmazonECSManaged"
    value               = "true"
    propagate_at_launch = true
  }
}
