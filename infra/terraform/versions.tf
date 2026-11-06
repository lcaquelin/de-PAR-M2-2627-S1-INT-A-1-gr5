terraform {
  required_version = ">= 1.9"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.4"
    }
  }
  backend "gcs" {
    bucket = "data-engineering-i1-g05-tfstate"
    prefix = "platform"
  }
}
