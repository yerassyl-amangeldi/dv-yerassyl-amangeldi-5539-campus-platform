#!/usr/bin/env bash
# Проверяет, что приложение живо (/healthz) и готово (/readyz).
set -euo pipefail
[[ $# -eq 1 ]] || { echo "usage: $0 <url>" >&2; exit 2; }
for path in /healthz /readyz; do
  curl -fsS -m 5 "$1$path"   # -f: при ошибке HTTP скрипт завершится с кодом не 0
  echo
done
