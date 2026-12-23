#!/usr/bin/env bash
# Те же параметры, что у helm_release в infra/platform. Чарты качаются из репозиториев.
set -euo pipefail

cd "$(dirname "$0")/.."

ISTIO_REPO="https://blob.istio.io/istio-release/charts"
ISTIO_VER="1.25.5"
PROM_REPO="https://prometheus-community.github.io/helm-charts"
PROM_VER="65.1.1"
K8S_VERSION="1.31.0"

render_istio() {
  local env="$1"
  local istiod_replicas="$2"
  local gw_replicas="$3"
  local istiod_cpu="$4"
  local istiod_mem="$5"
  local gw_cpu="$6"
  local gw_mem="$7"

  echo "== istio-base $env $ISTIO_VER"
  helm template istio-base base \
    --repo "$ISTIO_REPO" \
    --version "$ISTIO_VER" \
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
  helm template istiod istiod \
    --repo "$ISTIO_REPO" \
    --version "$ISTIO_VER" \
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
  helm template istio-ingressgateway gateway \
    --repo "$ISTIO_REPO" \
    --version "$ISTIO_VER" \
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
  helm template kube-prometheus-stack kube-prometheus-stack \
    --repo "$PROM_REPO" \
    --version "$PROM_VER" \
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
