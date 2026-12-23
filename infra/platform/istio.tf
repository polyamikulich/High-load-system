resource "helm_release" "istio_base" {
  name             = "istio-base"
  repository       = "https://blob.istio.io/istio-release/charts"
  chart            = "base"
  version          = var.istio_version
  namespace        = "istio-system"
  create_namespace = true
}

resource "helm_release" "istiod" {
  name       = "istiod"
  repository = "https://blob.istio.io/istio-release/charts"
  chart      = "istiod"
  version    = var.istio_version
  namespace  = "istio-system"

  values = [
    yamlencode({
      # В чарте istiod 1.25.5 HPA включен по умолчанию, max 5, min 1.
      # Тогда replicaCount не пишется в Deployment. Выключаю, иначе в REQUESTS надо
      # считать 5 подов: со шлюзом это 2304 МиБ в prod и 896 МиБ в dev.
      autoscaleEnabled = false
      replicaCount     = var.istiod_replica_count
      topologySpreadConstraints = [
        {
          maxSkew           = 1
          topologyKey       = "topology.kubernetes.io/zone"
          whenUnsatisfiable = "DoNotSchedule"
          labelSelector = {
            matchLabels = {
              app   = "istiod"
              istio = "pilot"
            }
          }
        }
      ]
      resources        = {
        requests = {
          cpu    = var.istiod_cpu
          memory = var.istiod_memory
        }
      }
      global = {
        proxy = {
          resources = {
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }
        }
      }
    })
  ]

  depends_on = [helm_release.istio_base]
}

resource "helm_release" "istio_gateway" {
  name       = "istio-ingressgateway"
  repository = "https://blob.istio.io/istio-release/charts"
  chart      = "gateway"
  version    = var.istio_version
  namespace  = "istio-system"

  values = [
    yamlencode({
      replicaCount = var.gateway_replica_count
      # В чарте gateway HPA включен по умолчанию и тогда replicaCount не читается.
      autoscaling = {
        enabled = false
      }
      topologySpreadConstraints = [
        {
          maxSkew           = 1
          topologyKey       = "topology.kubernetes.io/zone"
          whenUnsatisfiable = "DoNotSchedule"
          labelSelector = {
            matchLabels = {
              app   = "istio-ingressgateway"
              istio = "ingressgateway"
            }
          }
        }
      ]
      resources = {
        requests = {
          cpu    = var.gateway_cpu
          memory = var.gateway_memory
        }
      }
      service = {
        type = "LoadBalancer"
        ports = [
          { name = "status-port", port = 15021, protocol = "TCP", targetPort = 15021, nodePort = 30021 },
          { name = "http", port = 80, protocol = "TCP", targetPort = 80, nodePort = 30080 },
          { name = "https", port = 443, protocol = "TCP", targetPort = 443, nodePort = 30443 }
        ]
      }
    })
  ]

  depends_on = [helm_release.istiod]
}
