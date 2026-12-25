locals {
  api_domain = "k3s-api.${var.domain}"
}

resource "cloudflare_dns_record" "api" {
  for_each = { for name, node in var.nodes : name => node if node.role == "master" }

  zone_id = var.cloudflare_zone_id
  name    = local.api_domain
  type    = "A"
  content = yandex_compute_instance.node[each.key].network_interface[0].nat_ip_address
  ttl     = 60
  proxied = false
  comment = "k3s-gitops ${each.key}"
}
