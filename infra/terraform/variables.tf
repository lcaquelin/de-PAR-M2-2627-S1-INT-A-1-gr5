# Their values come from terraform.tfvars, a copy of terraform.tfvars.example
# that git ignores. Names are built from them rather than written out, with
# two exceptions: the state bucket in versions.tf, because a backend cannot
# read variables, and the words "Group 5" in the bronze dataset's
# description, kept as they are on the live dataset.

variable "project_id" {
  description = "The Google Cloud project everything lands in."
  type        = string
}

variable "group" {
  description = "Your group's short name, used to make names unique."
  type        = string
}
