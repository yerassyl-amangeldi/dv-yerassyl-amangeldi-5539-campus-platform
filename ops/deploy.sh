#!/usr/bin/env bash
# Разворачивает образ с указанным тегом. Запускается на сервере k3s из /opt/platform.
set -euo pipefail
[[ $# -eq 1 ]] || { echo "usage: $0 <image-tag>" >&2; exit 2; }
[[ $1 != latest ]] || { echo "latest is not allowed" >&2; exit 1; }
source /etc/platform.env
export HOME=/root KUBECONFIG=/etc/rancher/k3s/k3s.yaml
export PREFIX ACR STORAGE_ACCOUNT CLIENT_ID WORKSPACE_ID PUBLIC_IP IMAGE_TAG=$1
cd /opt/platform

# Подставляет ${ПЕРЕМЕННЫЕ} в YAML; остальные знаки $ не трогает
render() { envsubst '$PREFIX $ACR $STORAGE_ACCOUNT $CLIENT_ID $WORKSPACE_ID $PUBLIC_IP $IMAGE_TAG' <"$1"; }

# 1. Секреты и метки узлов
ops/sync-secrets.sh
kubectl label node "$PREFIX-server" role=data --overwrite
kubectl label node "$PREFIX-agent" role=ingress --overwrite

# 2. Токен для скачивания образов из реестра
token=$(az acr login -n "$ACR" --expose-token --query accessToken -o tsv)
kubectl -n "$PREFIX" create secret docker-registry "$PREFIX-acr" --docker-server="$ACR.azurecr.io" \
  --docker-username=00000000-0000-0000-0000-000000000000 --docker-password="$token" \
  --dry-run=client -o yaml | kubectl apply -f -

# 3. Мониторинг (Prometheus + Grafana) через Helm
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
render monitoring/values.yaml >/tmp/monitoring.yaml
helm upgrade --install "$PREFIX-mon" prometheus-community/kube-prometheus-stack \
  -n "$PREFIX" -f /tmp/monitoring.yaml --wait --timeout 10m
kubectl -n "$PREFIX" create configmap "$PREFIX-dashboard" --from-file=monitoring/dashboard.json \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$PREFIX" label configmap "$PREFIX-dashboard" grafana_dashboard=1 --overwrite

# 4. Приложение, база, логи
for file in k8s/*.yaml; do
  render "$file" | kubectl apply -f -
done
kubectl -n "$PREFIX" rollout status "statefulset/$PREFIX-mysql" --timeout=300s
kubectl -n "$PREFIX" rollout status "deploy/$PREFIX-app" --timeout=300s
echo "DEPLOY_OK $IMAGE_TAG"
