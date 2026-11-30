# INTENTIONAL: the public web VM's managed identity can read the sensitive storage it never uses.
# Edge from "compromised public VM" to "crown jewel storage" in the attack path
# ("Publicly accessible Azure VM with high or critical vulnerabilities has an assigned
#  managed identity that can read data from crown jewel storage").
resource "azurerm_role_assignment" "vm_reads_records" {
  scope                = azurerm_storage_account.sensitive.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_linux_virtual_machine.app.identity[0].principal_id
}
