#!/bin/bash
set -euo pipefail

echo "Creating service principal account for scripted login"

source /etc/Backup2Azure/backup2azure.conf

for var in account_name container_name; do
  if [ -z "${!var:-}" ]; then
    echo "Missing $var environment variable"
    exit 1
  fi
done


sp_name="sp-blob-pve-archive"

#Check if info has been passed as arguments
if [ $# -ge 2 ] && [ -n "$1" ] && [ -n "$2" ]; then
  az_subscription_id="$1"
  echo "az_subscription_id has been set to $az_subscription_id"
  az_storage_rg="$2"
  echo "az_storage_rg has been set to $az_storage_rg"
else
  echo "Missing az_subscription_id and/or az_storage_rg. Pass them as arguments when calling this script."
  exit 1
fi

az ad sp create-for-rbac --name $sp_name \
                         --role "Storage Blob Data Contributor" \
                         --scopes /subscriptions/${az_subscription_id}/resourceGroups/${az_storage_rg}/providers/Microsoft.Storage/storageAccounts/${account_name}/blobServices/default/containers/${container_name}