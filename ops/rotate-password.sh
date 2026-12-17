#!/usr/bin/env bash
# Ротация пароля app_rw: сначала новый пароль кладут в Key Vault, потом запускают этот скрипт.
set -euo pipefail
[[ $# -eq 0 ]] || { echo "usage: $0" >&2; exit 2; }
source /etc/platform.env
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# 1. Забрать новый пароль из Key Vault в Kubernetes
"$(dirname "$0")/sync-secrets.sh"
password=$(kubectl -n "$PREFIX" get secret "$PREFIX-secrets" -o jsonpath='{.data.db-app-rw-password}' | base64 -d)

# 2. Сменить пароль в MySQL (старый пока тоже действует, поэтому нет простоя)
echo "ALTER USER 'app_rw'@'%' IDENTIFIED BY '$password' RETAIN CURRENT PASSWORD;" |
  kubectl -n "$PREFIX" exec -i "$PREFIX-mysql-0" -c mysql -- sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -uroot'

# 3. Перезапустить приложение, чтобы оно прочитало новый пароль
kubectl -n "$PREFIX" rollout restart "deploy/$PREFIX-app"
kubectl -n "$PREFIX" rollout status "deploy/$PREFIX-app"
