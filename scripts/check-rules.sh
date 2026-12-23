#!/usr/bin/env bash
# Достает groups из PrometheusRule, гоняет promtool check rules и тест с одними 503.
set -euo pipefail

cd "$(dirname "$0")/.."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if command -v python3 >/dev/null 2>&1; then
  PY=python3
elif command -v python >/dev/null 2>&1; then
  PY=python
else
  echo "нужен python3 или python"
  exit 1
fi

extract() {
  local src="$1"
  local dst="$2"
  "$PY" - "$src" "$dst" <<'PY'
import sys
try:
    import yaml
except ImportError:
    sys.stderr.write("нужен PyYAML: python -m pip install pyyaml\n")
    sys.exit(1)

src, dst = sys.argv[1], sys.argv[2]
with open(src, encoding="utf-8") as f:
    docs = list(yaml.safe_load_all(f))

groups = []
for doc in docs:
    if not doc:
        continue
    if doc.get("kind") == "PrometheusRule":
        groups.extend(doc.get("spec", {}).get("groups", []))
    elif "groups" in doc:
        groups.extend(doc["groups"])

if not groups:
    sys.stderr.write("в %s нет groups\n" % src)
    sys.exit(1)

with open(dst, "w", encoding="utf-8") as f:
    yaml.safe_dump({"groups": groups}, f, allow_unicode=True)
PY
}

for f in monitoring/rules/*.yaml monitoring/rules/*.yml; do
  [ -e "$f" ] || continue
  out="$tmp/$(basename "$f")"
  echo "== extract $f"
  extract "$f" "$out"
  echo "== promtool check rules $f"
  promtool check rules "$out"
done

# Тест с одними 503: правила берем из извлеченного PrometheusRule, не из сырого CR.
extract monitoring/rules/sli-alerts.yaml "$tmp/sli-alerts.rules.yaml"
"$PY" - "$tmp/sli-alerts.rules.yaml" monitoring/tests/availability-503.yaml "$tmp/availability-503.yaml" <<'PY'
import sys
import yaml

rules, src, dst = sys.argv[1], sys.argv[2], sys.argv[3]
with open(src, encoding="utf-8") as f:
    test = yaml.safe_load(f)
test["rule_files"] = [rules]
with open(dst, "w", encoding="utf-8") as f:
    yaml.safe_dump(test, f, allow_unicode=True)
PY
echo "== promtool test rules monitoring/tests/availability-503.yaml"
promtool test rules "$tmp/availability-503.yaml"

echo "ok: правила prometheus"
