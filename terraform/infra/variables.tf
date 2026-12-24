variable "folder_id" {
  description = "ID каталога Yandex Cloud"
  type        = string
}

variable "subnets" {
  description = "Зона доступности и её диапазон адресов"
  type        = map(string)
  default = {
    ru-central1-a = "10.10.1.0/24"
    ru-central1-b = "10.10.2.0/24"
    ru-central1-d = "10.10.3.0/24"
  }
}
