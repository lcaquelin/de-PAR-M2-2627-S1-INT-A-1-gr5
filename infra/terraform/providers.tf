# One provider for the whole platform: the class project, and the region
# every resource of the group lives in.
provider "google" {
  project = var.project_id
  region  = "europe-west1"
}
