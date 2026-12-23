variable "cluster_host" {
  type = string
}

variable "cluster_ca_certificate" {
  type        = string
  description = "CA кластера в base64"
}

variable "cluster_token" {
  type      = string
  sensitive = true
}

variable "monitoring_values_file" {
  type        = string
  description = "monitoring-values-dev.yaml или monitoring-values-prod.yaml"
}

variable "istio_version" {
  type    = string
  default = "1.25.5"
}

variable "prometheus_chart_version" {
  type    = string
  default = "65.1.1"
}

variable "istiod_replica_count" {
  type = number
}

variable "gateway_replica_count" {
  type = number
}

variable "istiod_cpu" {
  type = string
}

variable "istiod_memory" {
  type = string
}

variable "gateway_cpu" {
  type = string
}

variable "gateway_memory" {
  type = string
}
