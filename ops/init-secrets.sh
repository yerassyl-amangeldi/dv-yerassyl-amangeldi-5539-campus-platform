#!/usr/bin/env bash
# Записывает случайные пароли в Key Vault. Значения нигде не печатаются.
set -euo pipefail
[[ $# -eq 3 ]] || { echo "usage: $0 <key-vault> <log-workspace> <resource-group>" >&2; exit 2; }
KV=$1 WORKSPACE=$2 RG=$3

for name in secret-key mysql-root-password db-admin-password db-app-rw-password \
  db-app-ro-password db-exporter-password clickhouse-password grafana-password; do
  # уже заполненный секрет не меняем, чтобы повторный запуск не сломал базу
  [[ $(az keyvault secret show --vault-name "$KV" -n "$name" --query value -o tsv) == placeholder ]] || continue
  # "Aa1" гарантирует заглавную, строчную и цифру; дальше 32 случайных символа
  az keyvault secret set --vault-name "$KV" -n "$name" --value "Aa1$(openssl rand -hex 16)" -o none
  echo "set $name"
done

# Ключ Log Analytics, его использует Fluent Bit
key=$(az monitor log-analytics workspace get-shared-keys -g "$RG" -n "$WORKSPACE" --query primarySharedKey -o tsv)
az keyvault secret set --vault-name "$KV" -n log-workspace-key --value "$key" -o none
echo "set log-workspace-key"
