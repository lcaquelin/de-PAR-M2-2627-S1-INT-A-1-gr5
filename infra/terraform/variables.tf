# Their values come from terraform.tfvars, a copy of terraform.tfvars.example
# that git ignores. Nothing else in the files names the project or the group,
# so the same files can declare the platform for another group or project.

variable "project_id" {
  description = "The Google Cloud project everything lands in."
  type        = string
}

variable "group" {
  description = "Your group's short name, used to make names unique."
  type        = string
}
