# Which Terraform and which provider this platform is declared with, and
# where its state lives.
terraform {
  # Any 1.x from 1.9 on; a 2.0 could change the language, so it is excluded.
  required_version = "~> 1.9"

  required_providers {
    google = {
      source = "hashicorp/google"
      # Any 8.x from 8.4 on. The exact version in use (8.10.0) is fixed by
      # .terraform.lock.hcl, which is committed.
      version = "~> 8.4"
    }
  }

  # Shared state, in a versioned bucket made by hand once
  # (docs/adr/0008-remote-state.md).
  backend "gcs" {
    bucket = "data-engineering-i1-g05-tfstate"
    prefix = "platform"
  }
}
