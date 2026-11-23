# The bronze dataset was first declared, and imported, as
# google_bigquery_dataset.silver. This block tells Terraform that it is the
# same dataset under a new name. Without it, plan proposes to import
# google_bigquery_dataset.bronze and to destroy google_bigquery_dataset.silver:
# two names for one dataset, g05_bronze.
moved {
  from = google_bigquery_dataset.silver
  to   = google_bigquery_dataset.bronze
}
