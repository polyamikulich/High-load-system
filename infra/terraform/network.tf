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

  ingress {
    description    = "HTTPS на входной шлюз"
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description    = "HTTP, редирект на HTTPS делает шлюз"
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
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
