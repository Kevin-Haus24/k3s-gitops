resource "yandex_iam_service_account" "terraform" {
  name        = "terraform"
  description = "Terraform for k3s-gitops"
}

resource "yandex_resourcemanager_folder_iam_member" "terraform" {
  for_each = toset(["compute.editor", "vpc.admin"])

  folder_id = var.folder_id
  role      = each.value
  member    = "serviceAccount:${yandex_iam_service_account.terraform.id}"
}

resource "yandex_storage_bucket" "tfstate" {
  bucket    = "tfstate-${var.folder_id}"
  folder_id = var.folder_id

  versioning {
    enabled = true
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "yandex_storage_bucket_iam_binding" "tfstate" {
  bucket  = yandex_storage_bucket.tfstate.bucket
  role    = "storage.editor"
  members = ["serviceAccount:${yandex_iam_service_account.terraform.id}"]
}

resource "yandex_iam_service_account_static_access_key" "terraform" {
  service_account_id = yandex_iam_service_account.terraform.id
  description        = "Access to the tfstate bucket"
}
