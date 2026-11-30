#!/usr/bin/env bash
# One-time setup of the Azure Storage backend for infra/azure/terraform (idempotent).
# Creates a resource group, a locked-down storage account and a "tfstate" container, and
# grants your signed-in identity Storage Blob Data Contributor so Terraform can use
# Entra ID auth (use_azuread_auth = true) instead of account keys.
# Names must match the backend block in infra/azure/terraform/versions.tf.
# Needs: az login, Owner (or User Access Administrator) on the subscription.
set -euo pipefail

RG="${TFSTATE_RG:-ddlab-tfstate-rg}"
SA="${TFSTATE_SA:-tfstatemdorn}"
CONTAINER="${TFSTATE_CONTAINER:-tfstate}"
LOCATION="${LOCATION:-eastus}"

SUB_ID="$(az account show --query id -o tsv)"
ME="$(az ad signed-in-user show --query id -o tsv)"
echo "Subscription: $SUB_ID   state: $RG/$SA/$CONTAINER ($LOCATION)"

az group create -n "$RG" -l "$LOCATION" --tags Project=dd-attack-path-lab Purpose=terraform-state -o none

if ! az storage account show -n "$SA" -g "$RG" -o none 2>/dev/null; then
  az storage account create -n "$SA" -g "$RG" -l "$LOCATION" \
    --sku Standard_LRS --kind StorageV2 \
    --min-tls-version TLS1_2 --https-only true \
    --allow-blob-public-access false --allow-shared-key-access false \
    --tags Project=dd-attack-path-lab Purpose=terraform-state -o none
fi
# Versioning keeps old state copies (like the versioned S3 bucket used for AWS).
az storage account blob-service-properties update -n "$SA" -g "$RG" --enable-versioning true -o none

SA_ID="$(az storage account show -n "$SA" -g "$RG" --query id -o tsv)"
if [ -z "$(az role assignment list --assignee "$ME" --scope "$SA_ID" --role "Storage Blob Data Contributor" --query '[0].id' -o tsv)" ]; then
  az role assignment create --assignee-object-id "$ME" --assignee-principal-type User \
    --role "Storage Blob Data Contributor" --scope "$SA_ID" -o none
fi

# Role assignments take a minute or two to propagate; retry the data-plane call.
for i in $(seq 1 12); do
  if az storage container create -n "$CONTAINER" --account-name "$SA" --auth-mode login -o none 2>/dev/null; then
    echo "Ready: terraform -chdir=infra/azure/terraform init"
    exit 0
  fi
  echo "waiting for the role assignment to propagate ($i/12)..."
  sleep 15
done
echo "Could not create the container yet; re-run this script in a few minutes." >&2
exit 1
