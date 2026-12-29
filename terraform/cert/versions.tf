terraform {
  required_version = "~> 1.17.0"

  required_providers {
    acme = {
      source  = "vancluever/acme"
      version = "~> 3.2.1"
    }
  }

  backend "s3" {
    endpoints = {
      s3 = "https://storage.yandexcloud.net"
    }
    region       = "ru-central1"
    key          = "cert/terraform.tfstate"
    use_lockfile = true

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
  }
}

provider "acme" {
  server_url = "https://acme-v02.api.letsencrypt.org/directory"
}
