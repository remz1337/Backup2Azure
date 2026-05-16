#!/bin/bash
set -euo pipefail

logfile="/var/log/backup2azure.log"

function validate_env(){
  for var in account_name container_name sp_app_id sp_password sp_tenant_id email search_dir tier; do
    if [ -z "${!var:-}" ]; then
      echo "Missing $var environment variable"
      exit 1
    fi
  done
}

validate_env
echo "Uploading backups..."

#file_pattern=vzdump-*.tar.zst
#*.tar.zst for CT and pve host backups
#*.vma.zst for VM backups
pve_config_file_pattern=pve-host*.zst
backups_file_pattern=vzdump*.zst
#after=$(date -u --date="90 days ago" +"%Y-%m-%dT%H:%M:%SZ")

#Measure upload time
start=$(date +%s)

if ! az login --service-principal -u "${sp_app_id}" -p "${sp_password}" --tenant "${sp_tenant_id}"; then
    echo "Azure login failed. Check service principal credentials in /etc/Backup2Azure/backup2azure.conf (client secret may have expired)."
    exit 1
fi

echo "Starting upload of PVE host config..."
if ! az storage blob upload-batch -d "$container_name" --account-name "$account_name" --auth-mode login -s "$search_dir" --pattern "$pve_config_file_pattern" --tier "$tier" --overwrite false; then
    echo "Exception while uploading PVE host config."
fi

echo "Starting upload of backups..."
# Retry: a backup file may disappear between the moment the upload command is launched
# and the moment that specific file is read. Example: total upload spans 2 days and a
# machine is backed up daily while we're still uploading (only latest backup is kept).
n=0
until [ "$n" -ge 3 ]
do
    az storage blob upload-batch -d "$container_name" --account-name "$account_name" --auth-mode login -s "$search_dir" --pattern "$backups_file_pattern" --tier "$tier" --overwrite false && break
    echo "Exception while uploading backups."
    n=$((n+1))
    sleep 5
done

end=$(date +%s)
seconds=$((end-start))
elapsed=$(date -d@"$seconds" -u +"%j days %H:%M:%S")

body=$(cat <<-END
Upload of homelab backups to cloud completed.
Job time: $elapsed

END
)

mail -A "$logfile" -s "[Homelab] Offsite backup completed" "$email" <<< "$body"

echo "Done uploading backups"
