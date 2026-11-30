variable "region" {
  description = "AWS region. Must be a region where Datadog Agentless Scanning is deployed."
  type        = string
  default     = "us-east-2"
}

variable "aws_profile" {
  description = "AWS CLI profile for the sandbox account. null uses the default credential chain."
  type        = string
  default     = null
}

variable "owner" {
  description = "Owner tag (your email or handle)."
  type        = string
}

variable "name_prefix" {
  description = "Prefix for resource names. A random suffix is appended."
  type        = string
  default     = "ddlab"
}

variable "instance_type" {
  description = "EC2 instance type. t3.micro is enough for the app; use t3.small if the Agent is installed."
  type        = string
  default     = "t3.micro"
}

variable "ami_name_pattern" {
  description = "Name filter for an OLD Canonical Ubuntu AMI. The most recent match is used."
  type        = string
  # INTENTIONAL: 2023 build of Ubuntu 22.04 -> host vulnerability findings (kernel, openssl, glibc...)
  default = "ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-2023*"
}

variable "ingress_cidrs" {
  description = "CIDRs allowed to reach the app on port 80. Must include 0.0.0.0/0 for Datadog to call the host publicly accessible."
  type        = list(string)
  # INTENTIONAL: open to the world -> "publicly accessible" + SG misconfiguration
  default = ["0.0.0.0/0"]
}

variable "vpc_cidr" {
  description = "CIDR for the lab VPC."
  type        = string
  default     = "10.42.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR for the public subnet."
  type        = string
  default     = "10.42.1.0/24"
}

# ---------------------------------------------------------------------------
# Optional Datadog Agent on the instance
# ---------------------------------------------------------------------------

variable "install_datadog_agent" {
  description = "Install the Datadog Agent on the EC2 instance (SBOM + CSM Threats)."
  type        = bool
  default     = false
}

variable "datadog_api_key" {
  description = "Datadog API key. Required when install_datadog_agent = true or enable_ecs = true."
  type        = string
  default     = ""
  sensitive   = true
}

variable "datadog_site" {
  description = "Datadog site, e.g. datadoghq.com, us3.datadoghq.com, datadoghq.eu."
  type        = string
  default     = "datadoghq.com"
}

# ---------------------------------------------------------------------------
# Datadog source code integration (git metadata baked into the app image)
# ---------------------------------------------------------------------------

variable "git_repository_url" {
  description = "Git repository URL for Datadog source code integration (DD_GIT_REPOSITORY_URL)."
  type        = string
  default     = "https://github.com/mdorn/datadog-cloud-security-examples"
}

variable "git_commit_sha" {
  description = "Full commit SHA the app is deployed from (DD_GIT_COMMIT_SHA). The Makefile sets it from `git rev-parse HEAD`; otherwise export TF_VAR_git_commit_sha. The commit must be pushed."
  type        = string
  default     = ""

  validation {
    condition     = var.git_commit_sha == "" || can(regex("^[0-9a-f]{40}$", var.git_commit_sha))
    error_message = "git_commit_sha must be a full 40-character lowercase hex SHA (or empty)."
  }
}

# ---------------------------------------------------------------------------
# Scenario 02: CI/CD -> ECR -> ECS (EC2 launch type) on an old AMI
# ---------------------------------------------------------------------------

variable "enable_ecs" {
  description = "Deploy scenario 02 (ECR, ECS cluster on an old AMI, public ALB, Datadog Agent daemon, GitHub OIDC role)."
  type        = bool
  default     = false
}

variable "public_subnet_b_cidr" {
  description = "CIDR for the second public subnet (second AZ; the ALB needs two)."
  type        = string
  default     = "10.42.2.0/24"
}

variable "ecs_instance_type" {
  description = "ECS container instance type. t3.small fits the Datadog Agent + the app."
  type        = string
  default     = "t3.small"
}

variable "ecs_ami_name_pattern" {
  description = "Name filter for an OLD Amazon ECS-optimized AMI. The most recent match is used."
  type        = string
  # INTENTIONAL: Amazon Linux 2 ECS-optimized build from 2023 (AL2 is EOL 2026-06-30)
  # -> host vulnerability findings (kernel, glibc, openssl, docker, containerd, ECS agent...)
  default = "amzn2-ami-ecs-kernel-5.10-hvm-2.0.2023*-x86_64-ebs"
}

variable "github_repository" {
  description = "GitHub repo (owner/name) allowed to assume the CI/CD deploy role via OIDC."
  type        = string
  default     = "mdorn/datadog-cloud-security-examples"
}

variable "github_oidc_immutable_subject_prefix" {
  description = <<-EOT
    The repo's immutable OIDC subject prefix, for repos with use_immutable_subject = true
    (owner and repo IDs are embedded, e.g. "repo:owner@123/name@456"). Find it with:
      gh api repos/OWNER/REPO/actions/oidc/customization/sub --jq .sub_claim_prefix
    Set to "" if the repo uses the classic subject only.
  EOT
  type        = string
  default     = "repo:mdorn@81092/datadog-cloud-security-examples@1470650389"
}
