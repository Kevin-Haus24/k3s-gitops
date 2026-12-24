output "nodes" {
  description = "Адреса узлов"
  value = {
    for name, vm in yandex_compute_instance.node : name => {
      public  = vm.network_interface[0].nat_ip_address
      private = vm.network_interface[0].ip_address
    }
  }
}
