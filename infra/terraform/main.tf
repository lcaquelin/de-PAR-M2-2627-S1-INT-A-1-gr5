# The group bucket from lesson 2. Bronze lands under bronze/, and the
# lifecycle rules (the same as infra/lifecycle.json) move its objects to
# colder storage classes as they age.
resource "google_storage_bucket" "bronze" {
  name                        = "${var.project_id}-${var.group}"
  location                    = "EUROPE-WEST1"
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  force_destroy               = false

  # group and managed_by come from the provider (providers.tf). The labels of
  # lesson 2 (team, environment, lesson, pipeline) are kept as they were set:
  # they are not part of the convention and attribute nothing, but removing
  # them is not needed to make the bucket attributable. Cost reports group by
  # group, never by team.
  labels = {
    layer       = "bronze"
    team        = var.group
    environment = "prod"
    lesson      = "l02"
    pipeline    = "clickstream"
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

  # group comes from the provider, as on every resource: one key name for
  # one meaning, or a GROUP BY on the bill splits the group in two.
  labels = {
    layer = "bronze"
  }
}

# The three datasets below were made outside Terraform in lessons 4 and 5,
# and were adopted as they were, without labels; lesson 9 gives them the
# convention. Silver and gold still have no description.

# The working set, loaded into native tables partitioned by day (lesson 4,
# warehouse/01_native_tables.sql). Unlike silver and gold, it now has a
# description, written here: in the drift test of 2026-11-23, an apply that
# should have removed a description set by hand reported success and left
# it in place, so an absent description cannot be enforced (docs/infra.md).
resource "google_bigquery_dataset" "warehouse" {
  dataset_id  = "${var.group}_warehouse"
  location    = "europe-west1"
  description = "Lesson 4 warehouse: native tables, partitioned by day. Managed by Terraform in infra/terraform."

  labels = {
    layer = "warehouse"
  }
}

# Silver: the staging and intermediate views built by dbt (lesson 5).
resource "google_bigquery_dataset" "silver" {
  dataset_id = "${var.group}_silver"
  location   = "europe-west1"

  labels = {
    layer = "silver"
  }
}

# Gold: the star schema tables built by dbt (lesson 5).
resource "google_bigquery_dataset" "gold" {
  dataset_id = "${var.group}_gold"
  location   = "europe-west1"

  labels = {
    layer = "gold"
  }
}
