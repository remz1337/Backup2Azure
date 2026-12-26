#!/bin/bash
set -euo pipefail
logfile=/var/log/backup2azure.log
report() {
    local result=$? status=FAILED
    trap - EXIT
    if (( result == 0 )); then status=completed; fi
    if [[ -n ${email:-} ]]; then
        mail -A "$logfile" -s "[Homelab] Offsite upload $status" "$email" <<< "Azure upload $status (exit $result). Check the attached log for file coverage." || exit 1
    fi
    exit "$result"
}
trap report EXIT
for var in account_name container_name sp_app_id sp_password sp_tenant_id email search_dir tier; do
    if [[ -z ${!var:-} ]]; then echo "Missing $var"; exit 1; fi
done
az login --service-principal -u "$sp_app_id" -p "$sp_password" --tenant "$sp_tenant_id" --output none
upload() {
    local pattern=$1 attempt
    for attempt in 1 2 3; do
        echo "Uploading $pattern, attempt $attempt"
        if az storage blob upload-batch -d "$container_name" --account-name "$account_name" --auth-mode login -s "$search_dir" --pattern "$pattern" --tier "$tier" --overwrite false; then
            return 0
        fi
        if (( attempt < 3 )); then sleep 5; fi
    done
    echo "Upload failed for $pattern"
    return 1
}
failed=0
for pattern in 'pve-host*.zst' 'vzdump*.zst'; do
    if compgen -G "$search_dir/$pattern" >/dev/null; then
        upload "$pattern" || failed=1
    else
        echo "No files matched $pattern"
        failed=1
    fi
done
exit "$failed"
