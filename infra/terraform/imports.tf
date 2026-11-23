import {
  to = google_storage_bucket.bronze
  id = "data-engineering-i1-${var.group}"
}

import {
  to = google_bigquery_dataset.bronze
  id = "projects/${var.project_id}/datasets/${var.group}_bronze"
}