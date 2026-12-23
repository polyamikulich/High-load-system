env             = "dev"
folder_id       = "b1gdevfolder000000000"
default_zone    = "eu-a"
mdb_environment = "PRESTABLE"
k8s_version     = "1.31"
node_cores      = 4
node_memory_gb  = 16
node_disk_gb    = 32
nodes_per_zone  = 1

regions = {
  eu = {
    standby_region = ""
    zones = [
      { name = "eu-a", cidr = "10.10.0.0/24" }
    ]
  }
}

catalog_preset    = "s2.micro"
catalog_disk_gb   = 10
inventory_preset  = "s2.micro"
inventory_disk_gb = 10
booking_preset    = "s2.micro"
booking_disk_gb   = 10

redis_preset       = "b2.medium"
redis_disk_gb      = 8
opensearch_preset  = "s2.micro"
opensearch_disk_gb = 10
opensearch_hosts   = 1
kafka_preset       = "s2.micro"
kafka_disk_gb      = 10
kafka_brokers      = 1

photo_bucket_max_bytes = 10000000000
db_password            = "change-me-dev"
