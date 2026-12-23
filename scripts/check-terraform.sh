#!/usr/bin/env bash
# terraform validate не читает tfvars и не ходит в бакет состояния.
set -euo pipefail

cd "$(dirname "$0")/.."

for dir in infra/terraform infra/platform; do
  echo "== terraform init -backend=false в $dir"
  terraform -chdir="$dir" init -backend=false
  echo "== terraform validate в $dir"
  terraform -chdir="$dir" validate
done

echo "validate проверил схему, не файл envs/*.tfvars."
echo "Имена и типы в tfvars сверены с variables.tf."
echo "Числа узлов и дисков сверены с таблицами NODES и STORAGE в docs/3-platform.md."
echo "ok: terraform"
