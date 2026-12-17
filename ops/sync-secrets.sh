#!/usr/bin/env bash
# Копирует секреты из Key Vault в Kubernetes Secret. Запускается на сервере k3s.
set -euo pipefail
[[ $# -eq 0 ]] || { echo "usage: $0" >&2; exit 2; }
source /etc/platform.env   # PREFIX, KEY_VAULT, CLIENT_ID и т.д. (создаётся при загрузке VM)
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# Вход в Azure от имени VM (managed identity, без паролей и ключей)
az login --identity --client-id "$CLIENT_ID" -o none

# Временная папка в памяти, удаляется при выходе
dir=$(mktemp -d /dev/shm/secrets.XXXXXX)
trap 'rm -rf "$dir"' EXIT

for name in secret-key mysql-root-password db-admin-password db-app-rw-password db-app-ro-password \
  db-exporter-password clickhouse-password grafana-password log-workspace-key; do
  az keyvault secret show --vault-name "$KEY_VAULT" -n "$name" --query value -o tsv | tr -d '\n' >"$dir/$name"
done
echo -n admin >"$dir/grafana-user"

# "create --dry-run | apply" создаёт Secret или обновляет существующий
kubectl create namespace "$PREFIX" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$PREFIX" create secret generic "$PREFIX-secrets" --from-file="$dir" --dry-run=client -o yaml |
  kubectl apply -f -
