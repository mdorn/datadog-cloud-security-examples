terraform {
  required_version = ">= 1.10.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  # Remote state in Azure Storage, created once by scripts/azure_bootstrap_state.sh.
  # Backend blocks cannot use variables; edit here (and in the script) if these change.
  # Auth is your `az login` identity (Entra ID), not storage account keys.
  backend "azurerm" {
    resource_group_name  = "ddlab-tfstate-rg"
    storage_account_name = "tfstatemdorn"
    container_name       = "tfstate"
    key                  = "datadog-cloud-security-examples/azure/terraform.tfstate"
    use_azuread_auth     = true
  }
}
