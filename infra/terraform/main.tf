resource "google_storage_bucket" "bronze" {
  name                        = "data-engineering-i1-${var.group}"
  location                    = "EUROPE-WEST1"
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  force_destroy               = false

  labels = {
    environment = "prod"
    lesson      = "l02"
    pipeline    = "clickstream"
    team        = var.group
  }

  soft_delete_policy {
    retention_duration_seconds = 604800
  }

  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
    condition {
      age            = 30
      matches_prefix = ["bronze/"]
    }
  }

  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "COLDLINE"
    }
    condition {
      age            = 90
      matches_prefix = ["bronze/"]
    }
  }

  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "ARCHIVE"
    }
    condition {
      age            = 365
      matches_prefix = ["bronze/"]
    }
  }
}

resource "google_bigquery_dataset" "bronze" {
  dataset_id  = "${var.group}_bronze"
  location    = "europe-west1"
  description = "Group 5 bronze: external tables over gs://data-engineering-i1-${var.group}/bronze"

  labels = {
    group = var.group
    layer = "bronze"
  }
}