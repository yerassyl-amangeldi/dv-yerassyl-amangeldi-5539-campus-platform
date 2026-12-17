#!/usr/bin/env bash
# Восстанавливает базу из бэкапа. Без аргумента берёт самый свежий.
set -euo pipefail
[[ $# -le 1 ]] || { echo "usage: $0 [backup-name]" >&2; exit 2; }
source /etc/platform.env
export HOME=/root KUBECONFIG=/etc/rancher/k3s/k3s.yaml
az login --identity --client-id "$CLIENT_ID" -o none

# Имена содержат дату, поэтому последнее по алфавиту = самое новое
file=${1:-$(az storage blob list --account-name "$STORAGE_ACCOUNT" -c backups --auth-mode login \
  --query 'sort_by([], &name)[-1].name' -o tsv)}
az storage blob download --account-name "$STORAGE_ACCOUNT" -c backups -n "$file" -f "/tmp/$file" \
  --auth-mode login -o none
gunzip -c "/tmp/$file" | kubectl -n "$PREFIX" exec -i "$PREFIX-mysql-0" -c mysql -- \
  sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -uroot campus'
rm "/tmp/$file"
echo "restored from $file"
