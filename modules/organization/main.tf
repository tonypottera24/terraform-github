variable "billing_email" {
  description = "Current billing contact required by the provider during import."
  type        = string
  sensitive   = true
  nullable    = false
  validation {
    condition     = length(trimspace(var.billing_email)) > 0
    error_message = "Supply the current billing email."
  }
}

variable "baseline_name" {
  type = string
}

variable "default_repository_permission" {
  type = string
}

variable "repository_creation" {
  type = object({
    public   = bool
    private  = bool
    internal = bool
  })
  nullable = false
}

resource "github_organization_settings" "this" {
  billing_email                            = var.billing_email
  default_repository_permission            = var.default_repository_permission
  members_can_create_repositories          = anytrue(values(var.repository_creation))
  members_can_create_private_repositories  = var.repository_creation.private
  members_can_create_public_repositories   = var.repository_creation.public
  members_can_create_internal_repositories = var.repository_creation.internal
  members_can_fork_private_repositories    = false
  members_can_create_pages                 = false
  members_can_create_public_pages          = false
  members_can_create_private_pages         = false

  lifecycle {
    prevent_destroy = true
    # Manage member repository and Pages permissions. Profile, billing and security
    # settings retain their existing owners and must not inherit provider defaults.
    ignore_changes = [
      billing_email, blog, company, description, email, location, name, twitter_username,
      has_organization_projects, has_repository_projects,
      web_commit_signoff_required, advanced_security_enabled_for_new_repositories,
      dependabot_alerts_enabled_for_new_repositories, dependabot_security_updates_enabled_for_new_repositories,
      dependency_graph_enabled_for_new_repositories, secret_scanning_enabled_for_new_repositories,
      secret_scanning_push_protection_enabled_for_new_repositories
    ]
  }
}

resource "github_organization_ruleset" "baseline" {
  name        = var.baseline_name
  enforcement = "active"
  target      = "branch"

  conditions {
    repository_name {
      include = ["~ALL"]
      exclude = []
    }
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    # Keep the default branch reachable and preserve its history.
    deletion         = true
    non_fast_forward = true

    # Require authors to address review threads even when they can merge their own work.
    pull_request {
      required_approving_review_count   = 0
      required_review_thread_resolution = true
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}
