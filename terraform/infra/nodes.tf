data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2404-lts"
}

resource "yandex_compute_instance" "node" {
  for_each = var.nodes

  name        = each.key
  hostname    = each.key
  zone        = each.value.zone
  platform_id = "standard-v3"

  resources {
    cores         = each.value.cores
    memory        = each.value.memory
    core_fraction = 100
  }

  scheduling_policy {
    preemptible = true
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-ssd"
      size     = each.value.disk
    }
  }

  network_interface {
    subnet_id = yandex_vpc_subnet.k3s[each.value.zone].id
    nat       = true
    security_group_ids = concat(
      [yandex_vpc_security_group.nodes.id],
      each.value.role == "worker" ? [yandex_vpc_security_group.web.id] : []
    )
  }

  metadata = {
    ssh-keys = "ubuntu:${file("~/.ssh/id_ed25519.pub")}"
  }

  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image_id]
  }
}
