#!/usr/bin/env bash
# Манифесты Argo CD по схемам CRD. Запуск из корня репозитория.
set -euo pipefail

cd "$(dirname "$0")/.."

K8S_VERSION="1.31.0"
CRDS="https://raw.githubusercontent.com/datreeio/CRDs-catalog/main"

echo "== kubeconform deploy/argocd"
kubeconform -strict -kubernetes-version "$K8S_VERSION" \
  -schema-location default \
  -schema-location "$CRDS/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json" \
  -summary \
  deploy/argocd/projects/booking.yaml \
  deploy/argocd/projects/mesh.yaml \
  deploy/argocd/projects/observability.yaml \
  deploy/argocd/apps-dev.yaml \
  deploy/argocd/apps-prod.yaml

echo "ok: argocd"
