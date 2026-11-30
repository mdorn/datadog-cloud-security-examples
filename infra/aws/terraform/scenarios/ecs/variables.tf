variable "name_prefix" {
  description = "Prefix for every resource name in this scenario (root prefix + \"-ecs\")."
  type        = string
}

variable "region" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "public_subnet_ids" {
  description = "Two public subnets in different AZs. The container instance uses the first; the ALB uses both."
  type        = list(string)
}

variable "ingress_cidrs" {
  description = "CIDRs allowed to reach the ALB on port 80."
  type        = list(string)
}

variable "sensitive_bucket_arn" {
  description = "ARN of the scenario 01 bucket with synthetic SSNs (the attack path target)."
  type        = string
}

variable "instance_type" {
  type = string
}

variable "ami_name_pattern" {
  type = string
}

variable "github_repository" {
  description = "owner/name of the GitHub repo whose main branch may deploy."
  type        = string
}

variable "datadog_api_key" {
  description = "Datadog API key for the Agent daemon (stored in Secrets Manager)."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.datadog_api_key) > 0
    error_message = "enable_ecs = true needs datadog_api_key (export TF_VAR_datadog_api_key)."
  }
}

variable "datadog_site" {
  type = string
}

variable "github_oidc_immutable_subject_prefix" {
  description = "Immutable OIDC subject prefix (repo:owner@ID/name@ID), or \"\" for the classic subject only."
  type        = string
}
