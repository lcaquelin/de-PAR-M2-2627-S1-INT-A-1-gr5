import {
  to = google_storage_bucket.bronze
  id = "data-engineering-i1-g05"
}

import {
  to = google_bigquery_dataset.silver
  id = "projects/${var.project_id}/datasets/g05_bronze"
}
