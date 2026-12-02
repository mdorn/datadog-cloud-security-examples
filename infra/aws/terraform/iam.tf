data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "${local.name_prefix}-app-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

# INTENTIONAL: the web tier can read the sensitive bucket it never uses.
# This is the edge from "compromised public host" to "sensitive data" in the attack path.
data "aws_iam_policy_document" "read_sensitive_bucket" {
  statement {
    sid       = "ListSensitiveBucket"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [aws_s3_bucket.sensitive.arn]
  }

  statement {
    sid       = "ReadSensitiveObjects"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.sensitive.arn}/*"]
  }
}

resource "aws_iam_role_policy" "read_sensitive_bucket" {
  name   = "read-sensitive-bucket"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.read_sensitive_bucket.json
}

# INTENTIONAL: the same S3 read again as a customer-managed policy attached to the role.
# Experiment: def-000-5op / def-002-s3s never fired with the inline grant alone, so this
# tests whether Datadog's role -> bucket "can_read" edge is built from managed policies.
resource "aws_iam_policy" "read_sensitive_bucket" {
  name        = "${local.name_prefix}-read-sensitive-bucket"
  description = "Lab: web host can read the sensitive bucket (managed copy of the inline grant)"
  policy      = data.aws_iam_policy_document.read_sensitive_bucket.json
}

resource "aws_iam_role_policy_attachment" "read_sensitive_bucket" {
  role       = aws_iam_role.app.name
  policy_arn = aws_iam_policy.read_sensitive_bucket.arn
}

# Shell access through SSM Session Manager instead of SSH.
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "app" {
  name = "${local.name_prefix}-app-profile"
  role = aws_iam_role.app.name
}
