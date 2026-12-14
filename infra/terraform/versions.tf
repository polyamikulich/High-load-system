terraform {
  required_version = ">= 1.10.0"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = ">= 0.130.0, < 1.0.0"
    }
  }

  # Параметры бакета и блокировки лежат в envs/<окружение>.backend.hcl.
  # Проверка из задания запускает init -backend=false и этот блок не читает.
  backend "s3" {}
}

provider "yandex" {
  folder_id = var.folder_id
  zone      = var.default_zone
}
