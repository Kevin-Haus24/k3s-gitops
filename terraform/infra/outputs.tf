output "nodes" {
  description = "Адреса узлов"
  value = {
    for name, vm in yandex_compute_instance.node : name => {
      public  = vm.network_interface[0].nat_ip_address
      private = vm.network_interface[0].ip_address
    }
  }
}

output "ansible_inventory" {
  description = "Список машин для Ansible"
  value = templatefile("${path.module}/inventory.tftpl", {
    nodes      = var.nodes
    vms        = yandex_compute_instance.node
    api_domain = local.api_domain
    web_domain = local.web_domain
  })
}
