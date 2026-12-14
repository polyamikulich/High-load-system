env             = "prod"
folder_id       = "b1gprodfolder00000000"
default_zone    = "eu-a"
mdb_environment = "PRODUCTION"
k8s_version     = "1.31"
node_cores      = 16
node_memory_gb  = 64
node_disk_gb    = 64
nodes_per_zone  = 4

regions = {
  eu = {
    standby_region = "na"
    zones = [
      { name = "eu-a", cidr = "10.20.0.0/24" },
      { name = "eu-b", cidr = "10.20.1.0/24" }
    ]
  }
  na = {
    standby_region = "eu"
    zones = [
      { name = "na-a", cidr = "10.21.0.0/24" },
      { name = "na-b", cidr = "10.21.1.0/24" }
    ]
  }
  asia = {
    standby_region = "eu"
    zones = [
      { name = "asia-a", cidr = "10.22.0.0/24" },
      { name = "asia-b", cidr = "10.22.1.0/24" }
    ]
  }
}

catalog_preset    = "s3-c2-m8"
catalog_disk_gb   = 100
inventory_preset  = "s3-c2-m8"
inventory_disk_gb = 100
booking_preset    = "s3-c4-m16"
booking_disk_gb   = 800

redis_preset       = "hm3-c2-m8"
redis_disk_gb      = 16
opensearch_preset  = "s3-c2-m8"
opensearch_disk_gb = 50
opensearch_hosts   = 2
kafka_preset       = "s3-c2-m8"
kafka_disk_gb      = 100
kafka_brokers      = 3

photo_bucket_max_bytes = 5000000000000
db_password            = "change-me-prod"
