#!/usr/bin/env bash
# ServiceMonitor, PodMonitor и PrometheusRule по схемам CRD.
set -euo pipefail

cd "$(dirname "$0")/.."

K8S_VERSION="1.31.0"
CRDS="https://raw.githubusercontent.com/datreeio/CRDs-catalog/main"

echo "== kubeconform monitoring/scrape monitoring/rules"
kubeconform -strict -kubernetes-version "$K8S_VERSION" \
  -schema-location default \
  -schema-location "$CRDS/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json" \
  -summary \
  monitoring/scrape/apps.yaml \
  monitoring/scrape/proxies.yaml \
  monitoring/scrape/gateway.yaml \
  monitoring/rules/sli-alerts.yaml

echo "ok: monitoring"
