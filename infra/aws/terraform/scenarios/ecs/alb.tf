# ---------------------------------------------------------------------------
# Public ALB -> container instance (bridge networking, dynamic host ports)
# ---------------------------------------------------------------------------
resource "aws_security_group" "alb" {
  name        = "${var.name_prefix}-alb"
  description = "Lab ECS ALB (intentionally open)"
  vpc_id      = var.vpc_id
  tags        = merge(local.tags, { Name = "${var.name_prefix}-alb" })
}

# INTENTIONAL: HTTP open to 0.0.0.0/0 -> "publicly accessible" in the attack path
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  for_each = toset(var.ingress_cidrs)

  security_group_id = aws_security_group.alb.id
  description       = "HTTP to the to-do app"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = each.value
}

resource "aws_vpc_security_group_egress_rule" "alb_to_instance" {
  security_group_id            = aws_security_group.alb.id
  description                  = "To ECS dynamic host ports"
  ip_protocol                  = "tcp"
  from_port                    = 32768
  to_port                      = 65535
  referenced_security_group_id = aws_security_group.instance.id
}

resource "aws_vpc_security_group_ingress_rule" "instance_from_alb" {
  security_group_id            = aws_security_group.instance.id
  description                  = "ECS dynamic host ports from the ALB"
  ip_protocol                  = "tcp"
  from_port                    = 32768
  to_port                      = 65535
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_lb" "app" {
  name               = substr("${var.name_prefix}-alb", 0, 32)
  internal           = false # INTENTIONAL: internet-facing
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.public_subnet_ids

  # INTENTIONAL: invalid HTTP headers forwarded -> CSPM "ALB should drop invalid header fields"
  drop_invalid_header_fields = false
  # INTENTIONAL: no access_logs block -> CSPM "ALB access logging disabled"
  # INTENTIONAL: no deletion protection (lab hygiene, and a CSPM finding)
  enable_deletion_protection = false

  tags = local.tags
}

resource "aws_lb_target_group" "app" {
  name                 = substr("${var.name_prefix}-app", 0, 32)
  port                 = 5000
  protocol             = "HTTP"
  target_type          = "instance"
  vpc_id               = var.vpc_id
  deregistration_delay = 15

  health_check {
    path                = "/healthz"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = local.tags
}

# INTENTIONAL: plain HTTP listener, no HTTPS / no redirect -> CSPM "ALB should use HTTPS"
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }

  tags = local.tags
}
