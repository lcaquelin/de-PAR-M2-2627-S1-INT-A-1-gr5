# Infrastructure Documentation

## Resources

| Resource | Why it exists | Made by hand? |
| --- | --- | --- |
| `google_storage_bucket.bronze` | The raw landing zone storage bucket for Group 5 to hold ingested data files | no — adopted |
| `google_bigquery_dataset.silver` | The initial BigQuery dataset container for data processing and external table mappings | no — adopted |
| State bucket (`data-engineering-i1-g05-tfstate`) | Holds Terraform's remote state file; cannot manage itself | yes, once |

## Configuration Drift Exercise

- **Drift Caused:** Manually added a label directly via the Google Cloud Console on the storage bucket.
- **Plan Output:**
  ```text
  # google_storage_bucket.bronze will be updated in-place
    ~ resource "google_storage_bucket" "bronze" {
          name = "data-engineering-i1-g05"
        + labels = {
            + "owner" = "team"
          }
      }
  Plan: 0 to add, 1 to change, 0 to destroy.
