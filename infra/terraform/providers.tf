# One provider for the whole platform: the class project, and the region
# every resource of the group lives in.
provider "google" {
  project = var.project_id
  region  = "europe-west1"

  # Two of the three keys of the label convention (docs/costs.md), the same
  # on every resource: set here, a resource added later carries them without
  # anyone having to remember. The third, layer, differs per resource and is
  # set in main.tf.
  default_labels = {
    group      = var.group
    managed_by = "terraform"
  }
}
