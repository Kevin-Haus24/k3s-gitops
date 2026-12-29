variable "folder_id" {
  description = "ID каталога Yandex Cloud"
  type        = string
}

variable "subnets" {
  description = "Зона доступности и её диапазон адресов"
  type        = map(string)
  default = {
    ru-central1-a = "10.10.1.0/24"
    ru-central1-d = "10.10.3.0/24"
    ru-central1-e = "10.10.4.0/24"
  }
}

variable "admin_cidrs" {
  description = "Адреса, с которых разрешены SSH и Kubernetes API"
  type        = list(string)
}

variable "nodes" {
  description = "Узлы кластера: роль, зона и размер"
  type = map(object({
    role   = string
    zone   = string
    cores  = number
    memory = number
    disk   = number
  }))
  default = {
    master-1 = { role = "master", zone = "ru-central1-a", cores = 2, memory = 4, disk = 20 }
    master-2 = { role = "master", zone = "ru-central1-d", cores = 2, memory = 4, disk = 20 }
    master-3 = { role = "master", zone = "ru-central1-e", cores = 2, memory = 4, disk = 20 }
    worker-1 = { role = "worker", zone = "ru-central1-a", cores = 2, memory = 6, disk = 30 }
    worker-2 = { role = "worker", zone = "ru-central1-d", cores = 2, memory = 6, disk = 30 }
  }
}

variable "cloudflare_zone_id" {
  description = "ID зоны домена в Cloudflare"
  type        = string
}

variable "domain" {
  description = "Домен проекта, задаётся в файле .env"
  type        = string
}

variable "ssh_public_key" {
  description = "Открытый SSH-ключ для входа на машины"
  type        = string
}
