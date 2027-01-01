variable "repository" {
  type = string
}

variable "name" {
  type = string
}

variable "branch" {
  description = "Full ref or a GitHub ruleset selector."
  type        = string
  validation {
    condition     = var.branch == "~DEFAULT_BRANCH" || startswith(var.branch, "refs/heads/")
    error_message = "Specify a branch ref or ~DEFAULT_BRANCH."
  }
}

variable "protect_history" {
  description = "Prevent branch deletion and non-fast-forward pushes."
  type        = bool
  default     = false
  nullable    = false
}

variable "require_pull_request" {
  description = "Require a pull request with all review threads resolved and zero required approvals."
  type        = bool
  default     = false
  nullable    = false
}

variable "queue" {
  description = "Set queue parameters on the ruleset that owns merge scheduling."
  type = object({
    check_response_timeout_minutes    = number
    grouping_strategy                 = string
    max_entries_to_build              = number
    max_entries_to_merge              = number
    merge_method                      = string
    min_entries_to_merge              = number
    min_entries_to_merge_wait_minutes = number
  })
  default = null
}

variable "checks" {
  description = "Required contexts and their trusted GitHub App IDs."
  type = object({
    strict   = bool
    contexts = map(number)
  })
  default = null
  validation {
    condition = var.checks == null ? true : (
      length(var.checks.contexts) > 0 &&
      alltrue([for name, app in var.checks.contexts : trimspace(name) != "" && app > 0])
    )
    error_message = "Supply at least one named check with a positive GitHub App ID."
  }
}

resource "github_repository_ruleset" "this" {
  name        = var.name
  repository  = var.repository
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = [var.branch]
      exclude = []
    }
  }

  rules {
    deletion         = var.protect_history
    non_fast_forward = var.protect_history

    dynamic "pull_request" {
      for_each = var.require_pull_request ? [true] : []
      content {
        # Keep self-merges possible while blocking merges with open review threads.
        required_approving_review_count   = 0
        required_review_thread_resolution = true
      }
    }

    dynamic "merge_queue" {
      for_each = var.queue[*]
      content {
        check_response_timeout_minutes    = merge_queue.value.check_response_timeout_minutes
        grouping_strategy                 = merge_queue.value.grouping_strategy
        max_entries_to_build              = merge_queue.value.max_entries_to_build
        max_entries_to_merge              = merge_queue.value.max_entries_to_merge
        merge_method                      = merge_queue.value.merge_method
        min_entries_to_merge              = merge_queue.value.min_entries_to_merge
        min_entries_to_merge_wait_minutes = merge_queue.value.min_entries_to_merge_wait_minutes
      }
    }

    dynamic "required_status_checks" {
      for_each = var.checks[*]
      content {
        strict_required_status_checks_policy = required_status_checks.value.strict
        do_not_enforce_on_create             = false

        dynamic "required_check" {
          for_each = required_status_checks.value.contexts
          content {
            context        = required_check.key
            integration_id = required_check.value
          }
        }
      }
    }
  }

  lifecycle {
    prevent_destroy = true
    precondition {
      condition     = var.protect_history || var.require_pull_request || var.queue != null || var.checks != null
      error_message = "A branch ruleset must protect history, require a pull request, define a queue or require checks."
    }
  }
}
