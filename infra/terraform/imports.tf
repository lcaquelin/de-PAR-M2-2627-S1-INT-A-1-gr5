# Resources made by hand in the earlier lessons, adopted into the state
# rather than recreated. Once a resource is in the state, Terraform skips its
# import block. The blocks stay as the record of what was adopted, and so
# that a lost state can be rebuilt by importing again
# (docs/adr/0008-remote-state.md).

import {
  to = google_storage_bucket.bronze
  id = "data-engineering-i1-${var.group}"
}

import {
  to = google_bigquery_dataset.bronze
  id = "projects/${var.project_id}/datasets/${var.group}_bronze"
}
