resource "yandex_mdb_postgresql_cluster" "db" {
  for_each = local.pg

  name        = "${each.value.name}-${var.env}-${each.value.region}"
  environment = var.mdb_environment
  network_id  = yandex_vpc_network.this.id
  folder_id   = var.folder_id

  config {
    version = 16

    # Суточная копия Яндекса включена всегда. Держим ее 35 суток, как в требованиях.
    # Допустимый диапазон провайдера 7-60, значение по умолчанию 7.
    backup_retain_period_days = 35

    # 02:00 UTC. Европейский вечер, самый тяжелый час из раздела 5 требований, к этому времени уже прошел.
    backup_window_start {
      hours   = 2
      minutes = 0
    }

    # WAL пишется на диск мастера и на диск кворумной реплики до ответа клиенту.
    # PITR у Managed PostgreSQL включен по умолчанию: копия плюс архив WAL.
    postgresql_config = {
      synchronous_commit = "SYNCHRONOUS_COMMIT_ON"
    }

    resources {
      resource_preset_id = each.value.preset
      disk_type_id       = "network-ssd"
      disk_size          = each.value.disk_gb
    }
  }

  # Имя нужно всем хостам сразу: без него провайдер не принимает priority.
  # При трех хостах кворум - одна случайная реплика из двух. Третий хост сам
  # коммит не держит. Приоритет только выбирает мастера: домашний хост 100,
  # вторая домашняя зона 50, резервный регион 0.
  host {
    zone            = var.regions[each.value.region].zones[0].name
    subnet_id       = yandex_vpc_subnet.nodes["${each.value.region}-${var.regions[each.value.region].zones[0].name}"].id
    name            = "home-a"
    priority        = 100
    backup_priority = 10
  }

  dynamic "host" {
    for_each = length(var.regions[each.value.region].zones) > 1 ? [1] : []
    content {
      zone            = var.regions[each.value.region].zones[1].name
      subnet_id       = yandex_vpc_subnet.nodes["${each.value.region}-${var.regions[each.value.region].zones[1].name}"].id
      name            = "home-b"
      priority        = 50
      backup_priority = 100
    }
  }

  dynamic "host" {
    for_each = each.value.critical && var.regions[each.value.region].standby_region != "" ? [1] : []
    content {
      zone            = var.regions[var.regions[each.value.region].standby_region].zones[0].name
      subnet_id       = yandex_vpc_subnet.nodes["${var.regions[each.value.region].standby_region}-${var.regions[var.regions[each.value.region].standby_region].zones[0].name}"].id
      name            = "standby"
      priority        = 0
      backup_priority = 20
    }
  }
}

resource "yandex_mdb_redis_cluster" "cache" {
  for_each = var.regions

  name        = "cache-${var.env}-${each.key}"
  environment = var.mdb_environment
  network_id  = yandex_vpc_network.this.id
  folder_id   = var.folder_id

  config {
    password = var.db_password
    version  = "7.2"
  }

  resources {
    resource_preset_id = var.redis_preset
    disk_type_id       = "network-ssd"
    disk_size          = var.redis_disk_gb
  }

  host {
    zone      = each.value.zones[0].name
    subnet_id = yandex_vpc_subnet.nodes["${each.key}-${each.value.zones[0].name}"].id
  }

  dynamic "host" {
    for_each = length(each.value.zones) > 1 ? [1] : []
    content {
      zone      = each.value.zones[1].name
      subnet_id = yandex_vpc_subnet.nodes["${each.key}-${each.value.zones[1].name}"].id
    }
  }
}

resource "yandex_mdb_opensearch_cluster" "listings" {
  for_each = var.regions

  name        = "listings-${var.env}-${each.key}"
  environment = var.mdb_environment
  network_id  = yandex_vpc_network.this.id
  folder_id   = var.folder_id

  config {
    version        = "2.15"
    admin_password = var.db_password

    opensearch {
      node_groups {
        name             = "data"
        hosts_count      = var.opensearch_hosts
        zone_ids         = [for z in each.value.zones : z.name]
        subnet_ids       = [for z in each.value.zones : yandex_vpc_subnet.nodes["${each.key}-${z.name}"].id]
        assign_public_ip = false
        roles            = ["data", "manager"]

        resources {
          resource_preset_id = var.opensearch_preset
          disk_size          = var.opensearch_disk_gb
          disk_type_id       = "network-ssd"
        }
      }
    }
  }
}

resource "yandex_mdb_kafka_cluster" "events" {
  for_each = var.regions

  name        = "events-${var.env}-${each.key}"
  environment = var.mdb_environment
  network_id  = yandex_vpc_network.this.id
  subnet_ids  = [for z in each.value.zones : yandex_vpc_subnet.nodes["${each.key}-${z.name}"].id]
  folder_id   = var.folder_id

  config {
    version = "3.6"
    # brokers_count у Яндекса - число брокеров в одной зоне, не сумма по кластеру.
    # В prod зон две и kafka_brokers = 3, итого 6 брокеров. В STORAGE то же число.
    brokers_count    = var.kafka_brokers
    zones            = [for z in each.value.zones : z.name]
    assign_public_ip = false

    kafka {
      resources {
        resource_preset_id = var.kafka_preset
        disk_type_id       = "network-ssd"
        disk_size          = var.kafka_disk_gb
      }
    }
  }
}

resource "yandex_iam_service_account" "storage" {
  name      = "booking-storage-${var.env}"
  folder_id = var.folder_id
}

resource "yandex_resourcemanager_folder_iam_member" "storage" {
  folder_id = var.folder_id
  role      = "storage.editor"
  member    = "serviceAccount:${yandex_iam_service_account.storage.id}"
}

resource "yandex_iam_service_account_static_access_key" "storage" {
  service_account_id = yandex_iam_service_account.storage.id
}

resource "yandex_storage_bucket" "photos" {
  for_each = var.regions

  bucket     = "booking-photos-${var.env}-${each.key}"
  access_key = yandex_iam_service_account_static_access_key.storage.access_key
  secret_key = yandex_iam_service_account_static_access_key.storage.secret_key
  max_size   = var.photo_bucket_max_bytes

  depends_on = [yandex_resourcemanager_folder_iam_member.storage]
}
