provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false # lab only: destroy cleans up fully
    }
  }
  subscription_id = var.subscription_id
}

resource "random_id" "suffix" {
  byte_length = 3
}

locals {
  name_prefix = "${var.name_prefix}-${random_id.suffix.hex}"
  service     = "todo-app-azure" # DD_SERVICE for the Azure deployment

  # Azure has no provider-level default tags; every resource sets tags = local.tags.
  tags = {
    Project     = "dd-attack-path-lab"
    Scenario    = "03-public-vm-to-sensitive-storage"
    Owner       = var.owner
    Environment = "sandbox"
    ManagedBy   = "terraform"
    env         = "attack-path-lab"
    service     = local.service
  }
}
