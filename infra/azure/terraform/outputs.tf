output "app_url" {
  description = "Public URL of todo-app-azure (allow ~5 min after apply for the Docker build)."
  value       = "http://${azurerm_public_ip.vm.ip_address}"
}

output "resource_group" {
  value = azurerm_resource_group.lab.name
}

output "vm_name" {
  value = azurerm_linux_virtual_machine.app.name
}

output "vm_id" {
  value = azurerm_linux_virtual_machine.app.id
}

output "image" {
  description = "The old Ubuntu image version actually used."
  value       = "Canonical:0001-com-ubuntu-server-jammy:22_04-lts-gen2:${var.image_version}"
}

output "storage_account" {
  value = azurerm_storage_account.sensitive.name
}

output "storage_account_id" {
  value = azurerm_storage_account.sensitive.id
}

output "storage_container_id" {
  description = "Mark this blob container as a crown jewel in Datadog (Cloud Security > Crown Jewels); def-000-b9x matches containers."
  value       = azurerm_storage_container.records.id
}

output "run_command" {
  description = "Run a shell command on the VM (no SSH). Append: --scripts \"<command>\""
  value       = "az vm run-command invoke -g ${azurerm_resource_group.lab.name} -n ${azurerm_linux_virtual_machine.app.name} --command-id RunShellScript"
}
