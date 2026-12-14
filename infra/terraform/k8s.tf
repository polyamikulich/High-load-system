resource "yandex_iam_service_account" "k8s" {
  name      = "booking-k8s-${var.env}"
  folder_id = var.folder_id
}

resource "yandex_iam_service_account" "nodes" {
  name      = "booking-nodes-${var.env}"
  folder_id = var.folder_id
}

resource "yandex_resourcemanager_folder_iam_member" "k8s_clusters" {
  folder_id = var.folder_id
  role      = "k8s.clusters.agent"
  member    = "serviceAccount:${yandex_iam_service_account.k8s.id}"
}

resource "yandex_resourcemanager_folder_iam_member" "k8s_nodes" {
  folder_id = var.folder_id
  role      = "k8s.tunnelClusters.agent"
  member    = "serviceAccount:${yandex_iam_service_account.nodes.id}"
}

resource "yandex_kubernetes_cluster" "this" {
  for_each = var.regions

  name       = "booking-${var.env}-${each.key}"
  folder_id  = var.folder_id
  network_id = yandex_vpc_network.this.id

  service_account_id      = yandex_iam_service_account.k8s.id
  node_service_account_id = yandex_iam_service_account.nodes.id

  master {
    version   = var.k8s_version
    public_ip = true

    zonal {
      zone      = each.value.zones[0].name
      subnet_id = yandex_vpc_subnet.nodes["${each.key}-${each.value.zones[0].name}"].id
    }
  }

  depends_on = [
    yandex_resourcemanager_folder_iam_member.k8s_clusters,
    yandex_resourcemanager_folder_iam_member.k8s_nodes,
  ]
}

resource "yandex_kubernetes_node_group" "workers" {
  for_each = local.zone_map

  cluster_id = yandex_kubernetes_cluster.this[each.value.region].id
  name       = "workers-${var.env}-${each.key}"

  allocation_policy {
    location {
      zone = each.value.zone
    }
  }

  instance_template {
    platform_id = var.node_platform

    resources {
      cores         = var.node_cores
      memory        = var.node_memory_gb
      core_fraction = 100
    }

    boot_disk {
      type = "network-ssd"
      size = var.node_disk_gb
    }

    network_interface {
      subnet_ids         = [yandex_vpc_subnet.nodes[each.key].id]
      security_group_ids = [yandex_vpc_security_group.nodes[each.value.region].id]
      nat                = false
    }

    scheduling_policy {
      preemptible = false
    }
  }

  scale_policy {
    fixed_scale {
      size = var.nodes_per_zone
    }
  }
}
