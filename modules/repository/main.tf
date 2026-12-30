variable "name" {
  type = string
}

variable "description" {
  type    = string
  default = ""
}

variable "homepage_url" {
  type    = string
  default = ""
}

variable "visibility" {
  type     = string
  default  = "private"
  nullable = false
  validation {
    condition     = contains(["private", "public", "internal"], var.visibility)
    error_message = "Choose private, public or internal visibility."
  }
}

variable "has_wiki" {
  type     = bool
  default  = false
  nullable = false
}

variable "archived" {
  type     = bool
  default  = false
  nullable = false
}

variable "allow_auto_merge" {
  type     = bool
  default  = true
  nullable = false
}

variable "delete_branch_on_merge" {
  type     = bool
  default  = true
  nullable = false
}

resource "github_repository" "this" {
  name         = var.name
  description  = var.description
  homepage_url = var.homepage_url
  visibility   = var.visibility
  archived     = var.archived

  # Keep collaboration in issues and pull requests unless a wiki is requested.
  has_issues      = true
  has_projects    = true
  has_discussions = false
  has_wiki        = var.has_wiki
  is_template     = false

  # Let branch rules decide readiness and clean up merged branches by default.
  allow_auto_merge       = var.allow_auto_merge
  delete_branch_on_merge = var.delete_branch_on_merge
  allow_merge_commit     = true
  allow_squash_merge     = true
  allow_rebase_merge     = true
  allow_update_branch    = false

  merge_commit_title          = "MERGE_MESSAGE"
  merge_commit_message        = "PR_TITLE"
  squash_merge_commit_title   = "COMMIT_OR_PR_TITLE"
  squash_merge_commit_message = "COMMIT_MESSAGES"

  lifecycle {
    prevent_destroy = true
  }
}

output "settings" {
  description = "Repository identity and collaboration settings for consumers."
  value = {
    full_name              = github_repository.this.full_name
    visibility             = github_repository.this.visibility
    description            = github_repository.this.description
    homepage_url           = github_repository.this.homepage_url
    has_issues             = github_repository.this.has_issues
    has_projects           = github_repository.this.has_projects
    has_discussions        = github_repository.this.has_discussions
    has_wiki               = github_repository.this.has_wiki
    allow_merge_commit     = github_repository.this.allow_merge_commit
    allow_squash_merge     = github_repository.this.allow_squash_merge
    allow_rebase_merge     = github_repository.this.allow_rebase_merge
    allow_auto_merge       = github_repository.this.allow_auto_merge
    delete_branch_on_merge = github_repository.this.delete_branch_on_merge
  }
}
