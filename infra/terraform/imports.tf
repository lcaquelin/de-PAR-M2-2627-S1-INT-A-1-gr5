# Resources made outside Terraform in the earlier lessons, adopted into the
# state rather than recreated. Once a resource is in the state, Terraform
# skips its import block. The blocks stay as the record of what was adopted,
# and so that a lost state can be rebuilt by importing again
# (docs/adr/0008-remote-state.md).

import {
  to = google_storage_bucket.bronze
  id = "${var.project_id}-${var.group}"
}

import {
  to = google_bigquery_dataset.bronze
  id = "projects/${var.project_id}/datasets/${var.group}_bronze"
}

import {
  to = google_bigquery_dataset.warehouse
  id = "projects/${var.project_id}/datasets/${var.group}_warehouse"
}

import {
  to = google_bigquery_dataset.silver
  id = "projects/${var.project_id}/datasets/${var.group}_silver"
}

import {
  to = google_bigquery_dataset.gold
  id = "projects/${var.project_id}/datasets/${var.group}_gold"
}
