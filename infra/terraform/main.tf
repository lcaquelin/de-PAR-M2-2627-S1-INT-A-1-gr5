# The group bucket from lesson 2. Bronze lands under bronze/, and the
# lifecycle rules (the same as infra/lifecycle.json) move its objects to
# colder storage classes as they age.
resource "google_storage_bucket" "bronze" {
  name                        = "data-engineering-i1-${var.group}"
  location                    = "EUROPE-WEST1"
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  force_destroy               = false

  # The labels as they are on the live bucket. Lesson 9 sets the group's
  # labelling convention.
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

# The dataset of external tables over the files in bronze/, which dbt reads
# as its sources. The tables are created by
# warehouse/00_bronze_airbyte_external.sql, not by Terraform.
resource "google_bigquery_dataset" "bronze" {
  dataset_id  = "${var.group}_bronze"
  location    = "europe-west1"
  description = "Group 5 bronze: external tables over gs://data-engineering-i1-${var.group}/bronze"

  labels = {
    group = var.group
    layer = "bronze"
  }
}
