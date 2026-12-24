resource "yandex_vpc_network" "k3s" {
  name = "k3s"
}

resource "yandex_vpc_subnet" "k3s" {
  for_each = var.subnets

  name           = "k3s-${each.key}"
  zone           = each.key
  network_id     = yandex_vpc_network.k3s.id
  v4_cidr_blocks = [each.value]
}
