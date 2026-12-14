output "clusters" {
  value = {
    for region, cluster in yandex_kubernetes_cluster.this :
    region => cluster.id
  }
}

output "ingress_ips" {
  value = {
    for region, addr in yandex_vpc_address.ingress :
    region => addr.external_ipv4_address[0].address
  }
}

output "photo_buckets" {
  value = {
    for region, bucket in yandex_storage_bucket.photos :
    region => bucket.bucket
  }
}
