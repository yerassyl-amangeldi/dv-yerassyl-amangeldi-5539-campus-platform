#!/usr/bin/env bash
# Делает дамп базы и загружает его в Blob Storage. Запускается по таймеру в 04:19 UTC.
set -euo pipefail
[[ $# -eq 0 ]] || { echo "usage: $0" >&2; exit 2; }
source /etc/platform.env
export HOME=/root KUBECONFIG=/etc/rancher/k3s/k3s.yaml
az login --identity --client-id "$CLIENT_ID" -o none

file=campus-$(date -u +%Y%m%d-%H%M%S).sql.gz
kubectl -n "$PREFIX" exec "$PREFIX-mysql-0" -c mysql -- sh -c \
  'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysqldump -uroot --single-transaction --set-gtid-purged=OFF campus' |
  gzip >"/tmp/$file"
az storage blob upload --account-name "$STORAGE_ACCOUNT" -c backups -n "$file" -f "/tmp/$file" \
  --auth-mode login -o none
rm "/tmp/$file"
echo "backup uploaded: $file"
