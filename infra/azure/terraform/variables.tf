variable "subscription_id" {
  description = "Azure subscription for the lab (an isolated sandbox subscription)."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
  default     = "eastus"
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

variable "vm_size" {
  description = <<-EOT
    VM size. Standard_D2as_v4 (2 vCPU, 8 GB, SCSI disks) has quota in most subscriptions.
    B-series sizes are cheaper but often blocked: Standard_B2s may be "NotAvailableForSubscription"
    and Standard_B2als_v2 often has 0 cores of quota. v6 sizes (e.g. Standard_D2als_v6) need NVMe
    disks, which this config doesn't set. Check quota first: az vm list-usage --location <region>
  EOT
  type        = string
  default     = "Standard_D2as_v4"
}

variable "image_version" {
  description = "Version of the Canonical Ubuntu 22.04 (jammy, gen2) marketplace image."
  type        = string
  # INTENTIONAL: a December 2023 build -> host vulnerability findings (kernel, openssl, glibc...)
  # List what's still published: az vm image list --all --publisher Canonical \
  #   --offer 0001-com-ubuntu-server-jammy --sku 22_04-lts-gen2 --location eastus -o table
  default = "22.04.202312060"
}

variable "ingress_cidrs" {
  description = "Source prefixes allowed to reach the app on port 80. Keep 0.0.0.0/0 so Datadog calls the VM publicly accessible."
  type        = list(string)
  # INTENTIONAL: open to the world -> "publicly accessible" + NSG misconfiguration
  default = ["0.0.0.0/0"]
}

variable "vnet_cidr" {
  type    = string
  default = "10.52.0.0/16"
}

variable "subnet_cidr" {
  type    = string
  default = "10.52.1.0/24"
}

# ---------------------------------------------------------------------------
# Datadog Agent on the VM (same bootstrap as the AWS EC2 instance)
# ---------------------------------------------------------------------------

variable "install_datadog_agent" {
  description = "Install the Datadog Agent on the VM (APM, AAP, Workload Protection, SBOM, misconfigurations)."
  type        = bool
  default     = false
}

variable "datadog_api_key" {
  description = "Datadog API key. Required when install_datadog_agent = true."
  type        = string
  default     = ""
  sensitive   = true
}

variable "datadog_site" {
  type    = string
  default = "datadoghq.com"
}

# ---------------------------------------------------------------------------
# Datadog source code integration (git metadata baked into the app image)
# ---------------------------------------------------------------------------

variable "git_repository_url" {
  type    = string
  default = "https://github.com/mdorn/datadog-cloud-security-examples"
}

variable "git_commit_sha" {
  description = "Last commit that touched app/ (the Makefile sets it). Must be pushed."
  type        = string
  default     = ""

  validation {
    condition     = var.git_commit_sha == "" || can(regex("^[0-9a-f]{40}$", var.git_commit_sha))
    error_message = "git_commit_sha must be a full 40-character lowercase hex SHA (or empty)."
  }
}
