variable "env" {
  type        = string
  description = "dev или prod"
}

variable "folder_id" {
  type        = string
  description = "Каталог Yandex Cloud, один на окружение"
}

variable "default_zone" {
  type        = string
  description = "Зона по умолчанию для провайдера, первая зона домашнего региона"
}

variable "mdb_environment" {
  type        = string
  description = "PRODUCTION или PRESTABLE"
}

variable "k8s_version" {
  type        = string
  description = "Версия Kubernetes. Схемы kubeconform должны совпадать с ней"
}

variable "node_platform" {
  type    = string
  default = "standard-v3"
}

variable "node_cores" {
  type = number
}

variable "node_memory_gb" {
  type = number
}

variable "node_disk_gb" {
  type = number
}

variable "nodes_per_zone" {
  type        = number
  description = "Фиксированное число узлов в одной зоне одного региона"
}

variable "regions" {
  description = "Регионы продукта. У prod их три, у dev один."
  type = map(object({
    standby_region = string
    zones = list(object({
      name = string
      cidr = string
    }))
  }))
}

variable "catalog_preset" {
  type = string
}

variable "catalog_disk_gb" {
  type = number
}

variable "inventory_preset" {
  type = string
}

variable "inventory_disk_gb" {
  type = number
}

variable "booking_preset" {
  type = string
}

variable "booking_disk_gb" {
  type = number
}

variable "redis_preset" {
  type = string
}

variable "redis_disk_gb" {
  type = number
}

variable "opensearch_preset" {
  type = string
}

variable "opensearch_disk_gb" {
  type = number
}

variable "opensearch_hosts" {
  type = number
}

variable "kafka_preset" {
  type = string
}

variable "kafka_disk_gb" {
  type = number
}

variable "kafka_brokers" {
  type        = number
  description = "Брокеры Kafka в одной зоне. Всего брокеров: это число умножить на число зон региона"
}

variable "photo_bucket_max_bytes" {
  type        = number
  description = "Потолок бакета с фото, байты, десятичные степени"
}

variable "db_password" {
  type      = string
  sensitive = true
}
