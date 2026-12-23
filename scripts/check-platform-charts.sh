#!/usr/bin/env bash
# Те же параметры, что у helm_release в infra/platform.
# Если репозиторий чартов недоступен, берем тот же архив из кэша Helm.
set -euo pipefail

cd "$(dirname "$0")/.."

ISTIO_REPO="https://blob.istio.io/istio-release/charts"
ISTIO_VER="1.25.5"
PROM_REPO="https://prometheus-community.github.io/helm-charts"
PROM_VER="65.1.1"
K8S_VERSION="1.31.0"
HELM_CACHE="${HELM_CACHE:-$HOME/.cache/helm/repository}"

chart_ref() {
  local name="$1"
  local ver="$2"
  local repo="$3"
  local cached="$HELM_CACHE/${name}-${ver}.tgz"
  if [ -f "$cached" ]; then
    echo "$cached"
  else
    echo "$repo/$name"
  fi
}

helm_template_chart() {
  local release="$1"
  local name="$2"
  local ver="$3"
  local repo="$4"
  shift 4
  local ref
  ref="$(chart_ref "$name" "$ver" "$repo")"
  if [ -f "$ref" ]; then
    helm template "$release" "$ref" "$@"
  else
    helm template "$release" "$name" --repo "$repo" --version "$ver" "$@"
  fi
}

render_istio() {
  local env="$1"
  local istiod_replicas="$2"
  local gw_replicas="$3"
  local istiod_cpu="$4"
  local istiod_mem="$5"
  local gw_cpu="$6"
  local gw_mem="$7"

  echo "== istio-base $env $ISTIO_VER"
  helm_template_chart istio-base base "$ISTIO_VER" "$ISTIO_REPO" \
    --namespace istio-system \
    >/dev/null

  echo "== istiod $env replicas=$istiod_replicas cpu=$istiod_cpu memory=$istiod_mem proxy=100m/128Mi"
  local istiod_values istiod_out
  istiod_values="$(mktemp)"
  istiod_out="$(mktemp)"
  cat >"$istiod_values" <<EOF
autoscaleEnabled: false
replicaCount: ${istiod_replicas}
resources:
  requests:
    cpu: ${istiod_cpu}
    memory: ${istiod_mem}
global:
  proxy:
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
topologySpreadConstraints:
  - maxSkew: 1
    topologyKey: topology.kubernetes.io/zone
    whenUnsatisfiable: DoNotSchedule
    labelSelector:
      matchLabels:
        app: istiod
        istio: pilot
EOF
  helm_template_chart istiod istiod "$ISTIO_VER" "$ISTIO_REPO" \
    --namespace istio-system \
    -f "$istiod_values" \
    >"$istiod_out"
  grep -q "replicas: ${istiod_replicas}" "$istiod_out"
  grep -q "topology.kubernetes.io/zone" "$istiod_out"
  if grep -q "kind: HorizontalPodAutoscaler" "$istiod_out"; then
    echo "у istiod остался HPA"
    exit 1
  fi
  rm -f "$istiod_values" "$istiod_out"

  echo "== istio-ingressgateway $env replicas=$gw_replicas cpu=$gw_cpu memory=$gw_mem type=LoadBalancer"
  local gw_values gw_out
  gw_values="$(mktemp)"
  gw_out="$(mktemp)"
  cat >"$gw_values" <<EOF
replicaCount: ${gw_replicas}
autoscaling:
  enabled: false
resources:
  requests:
    cpu: ${gw_cpu}
    memory: ${gw_mem}
topologySpreadConstraints:
  - maxSkew: 1
    topologyKey: topology.kubernetes.io/zone
    whenUnsatisfiable: DoNotSchedule
    labelSelector:
      matchLabels:
        app: istio-ingressgateway
        istio: ingressgateway
service:
  type: LoadBalancer
  ports:
    - name: status-port
      port: 15021
      protocol: TCP
      targetPort: 15021
      nodePort: 30021
    - name: http
      port: 80
      protocol: TCP
      targetPort: 80
      nodePort: 30080
    - name: https
      port: 443
      protocol: TCP
      targetPort: 443
      nodePort: 30443
EOF
  helm_template_chart istio-ingressgateway gateway "$ISTIO_VER" "$ISTIO_REPO" \
    --namespace istio-system \
    -f "$gw_values" \
    >"$gw_out"
  grep -q "type: LoadBalancer" "$gw_out"
  grep -q "replicas: ${gw_replicas}" "$gw_out"
  grep -q "topology.kubernetes.io/zone" "$gw_out"
  rm -f "$gw_values" "$gw_out"
}

render_istio dev 1 1 100m 128Mi 200m 256Mi
render_istio prod 2 2 200m 256Mi 500m 512Mi

need() {
  local file="$1"
  local label="$2"
  local pattern="$3"
  if ! grep -q "$pattern" "$file"; then
    echo "в выводе нет: $label"
    exit 1
  fi
  echo "есть: $label"
}

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

for env in dev prod; do
  echo "== kube-prometheus-stack $env $PROM_VER --include-crds --kube-version $K8S_VERSION"
  helm_template_chart kube-prometheus-stack kube-prometheus-stack "$PROM_VER" "$PROM_REPO" \
    --namespace monitoring \
    --include-crds \
    --kube-version "$K8S_VERSION" \
    -f "infra/platform/monitoring-values-$env.yaml" \
    >"$tmp"

  need "$tmp" "CRD Prometheus" "prometheuses.monitoring.coreos.com"
  need "$tmp" "CRD ServiceMonitor" "servicemonitors.monitoring.coreos.com"
  need "$tmp" "CRD PodMonitor" "podmonitors.monitoring.coreos.com"
  need "$tmp" "CRD PrometheusRule" "prometheusrules.monitoring.coreos.com"
  need "$tmp" "kind Prometheus" "kind: Prometheus"
  need "$tmp" "kind ServiceMonitor" "kind: ServiceMonitor"
  need "$tmp" "kind PodMonitor" "kind: PodMonitor"
  need "$tmp" "kind PrometheusRule" "kind: PrometheusRule"
  need "$tmp" "Deployment оператора" "prometheus-operator"
done

echo "ok: istio и kube-prometheus-stack"
