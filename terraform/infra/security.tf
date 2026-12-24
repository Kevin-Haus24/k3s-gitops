resource "yandex_vpc_security_group" "nodes" {
  name       = "k3s-nodes"
  network_id = yandex_vpc_network.k3s.id

  ingress {
    description       = "Узлы кластера общаются между собой"
    protocol          = "ANY"
    from_port         = 0
    to_port           = 65535
    predefined_target = "self_security_group"
  }

  ingress {
    description    = "SSH с моего адреса"
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = distinct(var.admin_cidrs)
  }

  ingress {
    description    = "Kubernetes API с моего адреса"
    protocol       = "TCP"
    port           = 6443
    v4_cidr_blocks = distinct(var.admin_cidrs)
  }

  egress {
    description    = "Исходящий трафик без ограничений"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "web" {
  name       = "k3s-web"
  network_id = yandex_vpc_network.k3s.id

  ingress {
    description    = "HTTP для всех"
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description    = "HTTPS для всех"
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}
