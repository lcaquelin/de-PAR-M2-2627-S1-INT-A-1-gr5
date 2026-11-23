# The group bucket from lesson 2. Bronze lands under bronze/, and the
# lifecycle rules (the same as infra/lifecycle.json) move its objects to
# colder storage classes as they age.
resource "google_storage_bucket" "bronze" {
  name                        = "${var.project_id}-${var.group}"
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

# Terraform declares the datasets below, not the tables in them.

# Bronze as BigQuery sees it: external tables over the files in bronze/,
# which dbt reads as its sources. The tables of lesson 2 were made by hand;
# the connector's are created by warehouse/00_bronze_airbyte_external.sql.
resource "google_bigquery_dataset" "bronze" {
  dataset_id  = "${var.group}_bronze"
  location    = "europe-west1"
  description = "Group 5 bronze: external tables over gs://${var.project_id}-${var.group}/bronze"

  labels = {
    group = var.group
    layer = "bronze"
  }
}

# The three datasets below were made outside Terraform in lessons 4 and 5,
# and are adopted as they were: no labels, and no description.

# The working set, loaded into native tables partitioned by day (lesson 4,
# warehouse/01_native_tables.sql). Unlike silver and gold, it now has a
# description, written here: in the drift test of 2026-11-23, an apply that
# should have removed a description set by hand reported success and left
# it in place, so an absent description cannot be enforced (docs/infra.md).
resource "google_bigquery_dataset" "warehouse" {
  dataset_id  = "${var.group}_warehouse"
  location    = "europe-west1"
  description = "Lesson 4 warehouse: native tables, partitioned by day. Managed by Terraform in infra/terraform."
}

# Silver: the staging and intermediate views built by dbt (lesson 5).
resource "google_bigquery_dataset" "silver" {
  dataset_id = "${var.group}_silver"
  location   = "europe-west1"
}

# Gold: the star schema tables built by dbt (lesson 5).
resource "google_bigquery_dataset" "gold" {
  dataset_id = "${var.group}_gold"
  location   = "europe-west1"
}
