variable "organization" {
  description = "Organization slug matching the provider owner."
  type        = string
}

variable "patterns" {
  description = "Action paths pinned to full commit IDs."
  type        = set(string)
  nullable    = false
  validation {
    condition = alltrue([
      for pattern in var.patterns : can(regex("^[a-zA-Z0-9_.-]+/[a-zA-Z0-9_./-]+@[0-9a-fA-F]{40}$", pattern))
    ])
    error_message = "Each allowed action must use a specific path and full Git commit ID."
  }
}

variable "allow_github_owned" {
  type = bool
}

resource "github_actions_organization_permissions" "this" {
  enabled_repositories = "all"
  # Limit third-party code to an explicit list of immutable revisions.
  allowed_actions      = "selected"
  sha_pinning_required = true
  allowed_actions_config {
    github_owned_allowed = var.allow_github_owned
    verified_allowed     = false
    patterns_allowed     = var.patterns
  }
  lifecycle {
    prevent_destroy = true
  }
}

resource "github_actions_organization_workflow_permissions" "this" {
  organization_slug = var.organization
  # Workflows must opt into write access and cannot approve pull requests.
  default_workflow_permissions     = "read"
  can_approve_pull_request_reviews = false
  lifecycle {
    prevent_destroy = true
  }
}
