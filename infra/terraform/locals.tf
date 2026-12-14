locals {
  zones = flatten([
    for region, spec in var.regions : [
      for z in spec.zones : {
        key    = "${region}-${z.name}"
        region = region
        zone   = z.name
        cidr   = z.cidr
      }
    ]
  ])

  zone_map = { for z in local.zones : z.key => z }

  databases = {
    catalog = {
      preset   = var.catalog_preset
      disk_gb  = var.catalog_disk_gb
      critical = false
    }
    inventory = {
      preset   = var.inventory_preset
      disk_gb  = var.inventory_disk_gb
      critical = true
    }
    booking = {
      preset   = var.booking_preset
      disk_gb  = var.booking_disk_gb
      critical = true
    }
  }

  pg = {
    for pair in setproduct(keys(var.regions), keys(local.databases)) :
    "${pair[0]}-${pair[1]}" => {
      region   = pair[0]
      name     = pair[1]
      preset   = local.databases[pair[1]].preset
      disk_gb  = local.databases[pair[1]].disk_gb
      critical = local.databases[pair[1]].critical
    }
  }
}
