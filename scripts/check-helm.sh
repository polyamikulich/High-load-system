#!/usr/bin/env bash
# Чарты приложений: lint и схема Kubernetes 1.31. Запуск из корня репозитория.
set -euo pipefail

cd "$(dirname "$0")/.."

K8S_VERSION="1.31.0"
charts=(
  search-service
  listing-service
  inventory-service
  booking-service
  payment-service
  search-indexer
  notification-service
)

for c in "${charts[@]}"; do
  for env in dev prod; do
    echo "== helm lint deploy/$c -f values-$env.yaml"
    helm lint "deploy/$c" -f "deploy/$c/values-$env.yaml"
    echo "== helm template $c values-$env.yaml | kubeconform $K8S_VERSION"
    helm template "$c" "deploy/$c" -f "deploy/$c/values-$env.yaml" \
      | kubeconform -strict -kubernetes-version "$K8S_VERSION" -schema-location default -summary
  done
done

echo "ok: чарты приложений"
