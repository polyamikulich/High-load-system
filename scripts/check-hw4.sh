#!/usr/bin/env bash
# Все проверки ДЗ#4 из корня репозитория.
set -euo pipefail

cd "$(dirname "$0")/.."

bash scripts/check-helm.sh
bash scripts/check-argocd.sh
bash scripts/check-monitoring.sh
bash scripts/check-rules.sh
bash scripts/check-terraform.sh
bash scripts/check-platform-charts.sh

echo "ok: hw4"
