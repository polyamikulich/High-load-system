resource "yandex_vpc_network" "this" {
  name      = "booking-${var.env}"
  folder_id = var.folder_id
}

resource "yandex_vpc_subnet" "nodes" {
  for_each = local.zone_map

  name           = "nodes-${var.env}-${each.key}"
  folder_id      = var.folder_id
  zone           = each.value.zone
  network_id     = yandex_vpc_network.this.id
  v4_cidr_blocks = [each.value.cidr]
}

resource "yandex_vpc_security_group" "nodes" {
  for_each = var.regions

  name       = "nodes-${var.env}-${each.key}"
  folder_id  = var.folder_id
  network_id = yandex_vpc_network.this.id

  # Балансировщик принимает 80 и 443 снаружи и пересылает на NodePort узлов.
  # Номера NodePort закреплены в Service istio-ingressgateway: 30080, 30443, 30021.
  ingress {
    description    = "NodePort HTTP шлюза, Service port 80"
    protocol       = "TCP"
    port           = 30080
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description    = "NodePort HTTPS шлюза, Service port 443"
    protocol       = "TCP"
    port           = 30443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description    = "NodePort status-port шлюза, Service port 15021"
    protocol       = "TCP"
    port           = 30021
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description       = "Проверки состояния сетевого балансировщика на NodePort шлюза"
    protocol          = "TCP"
    from_port         = 30021
    to_port           = 30443
    predefined_target = "loadbalancer_healthchecks"
  }

  ingress {
    description       = "Служебный трафик внутри сети кластера"
    protocol          = "ANY"
    from_port         = 0
    to_port           = 65535
    predefined_target = "self_security_group"
  }

  egress {
    description    = "Исходящий трафик к базам, брокеру и внешним провайдерам"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_address" "ingress" {
  for_each = var.regions

  name      = "ingress-${var.env}-${each.key}"
  folder_id = var.folder_id

  external_ipv4_address {
    zone_id = each.value.zones[0].name
  }
}
