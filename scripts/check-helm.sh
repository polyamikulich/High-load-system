#!/usr/bin/env bash
# Чарты приложений и mesh: lint и схема. Запуск из корня репозитория.
set -euo pipefail

cd "$(dirname "$0")/.."

K8S_VERSION="1.31.0"
CRDS="https://raw.githubusercontent.com/datreeio/CRDs-catalog/main"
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

for env in dev prod; do
  echo "== helm lint deploy/mesh -f values-$env.yaml"
  helm lint deploy/mesh -f "deploy/mesh/values-$env.yaml"
  echo "== helm template mesh values-$env.yaml | kubeconform CRD"
  helm template mesh deploy/mesh -f "deploy/mesh/values-$env.yaml" \
    | kubeconform -strict -kubernetes-version "$K8S_VERSION" \
      -schema-location default \
      -schema-location "$CRDS/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json" \
      -summary
done

echo "ok: чарты приложений и mesh"
