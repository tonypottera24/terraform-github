variable "repositories" {
  description = "Names of the private repositories whose Actions sharing policy this module manages."
  type        = set(string)
  nullable    = false
}

variable "shared_with_organization" {
  description = "Repositories that provide actions or reusable workflows to other private repositories in the organization."
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition     = length(setsubtract(var.shared_with_organization, var.repositories)) == 0
    error_message = "Each sharing exception must name a managed private repository."
  }
}

resource "github_actions_repository_access_level" "this" {
  for_each = var.repositories

  repository   = each.key
  access_level = contains(var.shared_with_organization, each.key) ? "organization" : "none"
}

output "access_levels" {
  description = "Actions access granted by each private repository."
  value       = { for name, policy in github_actions_repository_access_level.this : name => policy.access_level }
}
