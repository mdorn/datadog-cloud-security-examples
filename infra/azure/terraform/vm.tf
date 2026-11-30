locals {
  app_dir = "${path.module}/../../../app" # shared with every cloud (repo root app/)

  # Same delivery as AWS: every file under app/ is shipped in custom data and built on boot.
  app_files = {
    for f in fileset(local.app_dir, "**") :
    f => filebase64("${local.app_dir}/${f}")
    if !strcontains(f, "__pycache__") && !endswith(f, ".pyc")
  }

  custom_data = templatefile("${path.module}/../../shared/templates/user_data.sh.tftpl", {
    app_files             = local.app_files
    service               = local.service
    host_tags             = ["cloud:azure"]
    install_datadog_agent = var.install_datadog_agent
    datadog_api_key       = var.datadog_api_key
    datadog_site          = var.datadog_site
    git_repository_url    = var.git_repository_url
    git_commit_sha        = var.git_commit_sha
  })
}

# Azure requires an admin SSH key on Linux VMs. It is generated here and never used:
# no NSG rule allows port 22, and password auth is off. Shell access: `az vm run-command`.
resource "tls_private_key" "unused_admin" {
  algorithm = "ED25519"
}

resource "azurerm_linux_virtual_machine" "app" {
  name                  = "${local.name_prefix}-todo-app"
  location              = azurerm_resource_group.lab.location
  resource_group_name   = azurerm_resource_group.lab.name
  size                  = var.vm_size
  network_interface_ids = [azurerm_network_interface.vm.id]

  admin_username                  = "labadmin"
  disable_password_authentication = true
  admin_ssh_key {
    username   = "labadmin"
    public_key = tls_private_key.unused_admin.public_key_openssh
  }

  # INTENTIONAL: an old Ubuntu 22.04 build (see var.image_version) -> host vulnerabilities
  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = var.image_version
  }

  os_disk {
    name                 = "${local.name_prefix}-todo-app-osdisk"
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 30
    # INTENTIONAL: no disk encryption set / customer-managed key -> CSPM disk encryption finding
  }

  # INTENTIONAL: no encryption at host -> CSPM "VM encryption at host" finding
  encryption_at_host_enabled = false

  # INTENTIONAL: no Azure-managed patching (and unattended-upgrades is off in custom data)
  patch_mode            = "ImageDefault"
  patch_assessment_mode = "ImageDefault"

  # The managed identity is the attack-path edge to the storage account (iam.tf).
  identity {
    type = "SystemAssigned"
  }

  # Changing custom data replaces the VM (same as AWS user_data_replace_on_change).
  custom_data = base64encode(local.custom_data)

  # Managed boot diagnostics: serial console log for debugging boot (`az vm boot-diagnostics get-boot-log`).
  boot_diagnostics {}

  tags = merge(local.tags, { Name = "${local.name_prefix}-todo-app" })

  lifecycle {
    precondition {
      condition     = !var.install_datadog_agent || length(var.datadog_api_key) > 0
      error_message = "install_datadog_agent = true needs datadog_api_key (export TF_VAR_datadog_api_key)."
    }
    precondition {
      condition     = length(base64encode(local.custom_data)) < 65000
      error_message = "Custom data is over the 64 KB Azure limit. Move app delivery to a registry."
    }
  }
}

check "git_commit_sha_set" {
  assert {
    condition     = var.git_commit_sha != ""
    error_message = "git_commit_sha is empty, so Datadog source code integration will not link traces or vulns to code. Use `make plan CLOUD=azure`, or export TF_VAR_git_commit_sha=$(git log -1 --format=%H -- app)."
  }
}
