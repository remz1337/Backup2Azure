#!/bin/bash
set -euo pipefail

echo "Renewing service principal client secret"

config_file="/etc/Backup2Azure/backup2azure.conf"

if [ ! -f "$config_file" ]; then
  echo "Config file not found: $config_file"
  exit 1
fi

source "$config_file"

if [ -z "${sp_app_id:-}" ]; then
  echo "Missing sp_app_id in $config_file"
  exit 1
fi

echo "Logging in to Azure (interactive)..."
if ! az login; then
  echo "az login failed."
  exit 1
fi

echo "Resetting credentials for service principal $sp_app_id..."
new_password=$(az ad sp credential reset --id "$sp_app_id" --years 2 --query password -o tsv)

if [ -z "$new_password" ]; then
  echo "Failed to retrieve new password from az ad sp credential reset."
  exit 1
fi

cp "$config_file" "${config_file}.bak"
chmod 600 "${config_file}.bak"

sed -i "s|^sp_password=.*|sp_password=\"${new_password}\"|" "$config_file"
chmod 600 "$config_file"

echo "Updated sp_password in $config_file (backup at ${config_file}.bak)"
echo "Done."
