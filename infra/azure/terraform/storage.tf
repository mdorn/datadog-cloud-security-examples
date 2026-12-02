# Storage account with synthetic SSNs (the Azure counterpart of the S3 bucket).
# Sensitive Data Scanner only scans S3, so mark the customer-records blob container as a crown
# jewel in Datadog (Cloud Security > Crown Jewels); see CLAUDE.md "Scenario 03".
resource "azurerm_storage_account" "sensitive" {
  name                     = substr(replace("${local.name_prefix}records", "-", ""), 0, 24)
  resource_group_name      = azurerm_resource_group.lab.name
  location                 = azurerm_resource_group.lab.location
  account_tier             = "Standard"
  account_replication_type = "LRS"

  # INTENTIONAL: TLS 1.0 allowed -> CSPM "storage account minimum TLS version"
  min_tls_version = "TLS1_0"
  # INTENTIONAL: shared key (account key) access on -> CSPM "storage account allows shared key access"
  shared_access_key_enabled = true
  # INTENTIONAL: reachable from all networks (no firewall / private endpoint) -> CSPM network access finding
  public_network_access_enabled = true
  # INTENTIONAL: no infrastructure (double) encryption, no customer-managed key
  infrastructure_encryption_enabled = false
  # Containers stay private (like the S3 bucket): exposure is through the VM identity only.
  allow_nested_items_to_be_public = false

  # INTENTIONAL: no blob versioning, no soft delete -> CSPM data protection findings
  blob_properties {
    versioning_enabled = false
  }

  tags = merge(local.tags, { DataClassification = "confidential" })
}

resource "azurerm_storage_container" "records" {
  name                  = "customer-records"
  storage_account_id    = azurerm_storage_account.sensitive.id
  container_access_type = "private"
}

resource "azurerm_storage_blob" "records_txt" {
  name                 = "exports/customer_records.txt"
  storage_container_id = azurerm_storage_container.records.id
  type                 = "Block"
  source               = "${path.module}/../../../data/customer_records.txt"
  content_md5          = filemd5("${path.module}/../../../data/customer_records.txt")
  content_type         = "text/plain"
}

resource "azurerm_storage_blob" "records_csv" {
  name                 = "exports/customer_records.csv"
  storage_container_id = azurerm_storage_container.records.id
  type                 = "Block"
  source               = "${path.module}/../../../data/customer_records.csv"
  content_md5          = filemd5("${path.module}/../../../data/customer_records.csv")
  content_type         = "text/csv"
}
