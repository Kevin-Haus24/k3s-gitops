variable "domain" {
  description = "Домен проекта, задаётся в файле .env"
  type        = string
}

resource "acme_registration" "me" {}

resource "acme_certificate" "web" {
  account_key_pem    = acme_registration.me.account_key_pem
  common_name        = "k3s-status.${var.domain}"
  min_days_remaining = 30
  propagation_wait   = 60

  dns_challenge {
    provider = "cloudflare"
  }
}

output "certificate" {
  description = "Сертификат сайта вместе с цепочкой"
  value       = "${acme_certificate.web.certificate_pem}${acme_certificate.web.issuer_pem}"
}

output "private_key" {
  description = "Закрытый ключ сайта"
  value       = acme_certificate.web.private_key_pem
  sensitive   = true
}
