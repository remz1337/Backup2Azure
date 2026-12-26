#!/bin/bash
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
  echo "install.sh must be run as root"
  exit 1
fi

#Copy default config file if it doesn't exists
mkdir -p /etc/Backup2Azure
if [ ! -f "/etc/Backup2Azure/backup2azure.conf" ]; then
  cp backup2azure.conf /etc/Backup2Azure/
fi
#Restrict access — the config file contains the service principal client secret
chmod 600 /etc/Backup2Azure/backup2azure.conf

#Copy executable script
mkdir -p /opt/Backup2Azure
install -o root -g root -m 0755 AzUpload.sh /opt/Backup2Azure/AzUpload.sh

#Create backup upload service
cat <<EOF >/etc/systemd/system/backup2azure.timer
[Unit]
Description=Backup2Azure timer

[Timer]
Unit=backup2azure.service
#Every 3 months
#OnCalendar=quarterly
OnCalendar=*-02,05,08,11-15 01:00:00
Persistent=true

[Install]
WantedBy=timers.target
EOF

cat <<EOF >/etc/systemd/system/backup2azure.service
[Unit]
Description=Backup2Azure service
After=network.target
Wants=backup2azure.timer

[Service]
Type=oneshot
EnvironmentFile=/etc/Backup2Azure/backup2azure.conf
ExecStart=bash /opt/Backup2Azure/AzUpload.sh
StandardOutput=truncate:/var/log/backup2azure.log
StandardError=truncate:/var/log/backup2azure.log

[Install]
WantedBy=backup2azure.timer
EOF

systemctl enable -q --now backup2azure.timer

#Clean up the legacy azlogin keepalive units if they're present from an earlier install.
#AzUpload.sh logs in fresh each run, so a keepalive serves no purpose.
for unit in azlogin.timer azlogin.service; do
  if systemctl list-unit-files "$unit" >/dev/null 2>&1 && systemctl is-enabled -q "$unit" 2>/dev/null; then
    systemctl disable -q --now "$unit" || true
  fi
  rm -f "/etc/systemd/system/$unit"
done
systemctl daemon-reload
