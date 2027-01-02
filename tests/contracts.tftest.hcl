mock_provider "github" {}

run "new_repository" {
  command = plan
  module { source = "./modules/repository" }
  variables {
    name = "sample"
  }
  assert {
    condition = (
      output.settings.visibility == "private" && !output.settings.has_wiki &&
      output.settings.has_issues && !output.settings.has_projects && !output.settings.is_template &&
      output.settings.delete_branch_on_merge && output.settings.allow_auto_merge
    )
    error_message = "New repositories must be private with Issues, auto-merge and cleanup enabled and Projects, wikis and template mode disabled."
  }
  assert {
    condition = (
      output.settings.allow_merge_commit &&
      !output.settings.allow_squash_merge && !output.settings.allow_rebase_merge
    )
    error_message = "Only merge commits may be used to merge pull requests."
  }
}

run "explicit_repository_settings" {
  command = plan
  module { source = "./modules/repository" }
  variables {
    name                   = "example"
    visibility             = "public"
    has_wiki               = true
    has_issues             = false
    has_projects           = true
    is_template            = true
    allow_auto_merge       = false
    delete_branch_on_merge = false
  }
  assert {
    condition = (
      output.settings.visibility == "public" && output.settings.has_wiki &&
      !output.settings.has_issues && output.settings.has_projects && output.settings.is_template &&
      !output.settings.delete_branch_on_merge && !output.settings.allow_auto_merge
    )
    error_message = "An imported repository must keep its declared settings."
  }
}

run "protect_history_without_ci" {
  command = plan
  module { source = "./modules/repository-ruleset" }
  variables {
    name            = "History"
    repository      = "sample"
    branch          = "~DEFAULT_BRANCH"
    protect_history = true
  }
  assert {
    condition = (
      one(github_repository_ruleset.this.rules).deletion &&
      one(github_repository_ruleset.this.rules).non_fast_forward &&
      length(one(github_repository_ruleset.this.rules).pull_request) == 0 &&
      length(one(github_repository_ruleset.this.rules).required_status_checks) == 0 &&
      length(one(github_repository_ruleset.this.rules).merge_queue) == 0
    )
    error_message = "Protect history without requiring a check or a merge queue."
  }
}

run "pull_request_only" {
  command = plan
  module { source = "./modules/repository-ruleset" }
  variables {
    name                 = "Pull requests"
    repository           = "sample"
    branch               = "~DEFAULT_BRANCH"
    require_pull_request = true
  }
  assert {
    condition = (
      one(one(github_repository_ruleset.this.rules).pull_request).required_approving_review_count == 0 &&
      one(one(github_repository_ruleset.this.rules).pull_request).required_review_thread_resolution &&
      length(github_repository_ruleset.this.bypass_actors) == 0 &&
      length(one(github_repository_ruleset.this.rules).required_status_checks) == 0 &&
      length(one(github_repository_ruleset.this.rules).merge_queue) == 0
    )
    error_message = "Require a pull request and resolved review threads without approvals, bypass actors, checks or a queue."
  }
}

run "trusted_checks" {
  command = plan
  module { source = "./modules/repository-ruleset" }
  variables {
    name       = "Quality"
    repository = "sample"
    branch     = "refs/heads/trunk"
    checks     = { strict = true, contexts = { quality = 123 } }
  }
  assert {
    condition = (
      !one(github_repository_ruleset.this.rules).deletion &&
      !one(github_repository_ruleset.this.rules).non_fast_forward &&
      one(one(github_repository_ruleset.this.rules).required_status_checks).strict_required_status_checks_policy &&
      one(one(one(github_repository_ruleset.this.rules).required_status_checks).required_check).integration_id == 123 &&
      length(one(github_repository_ruleset.this.rules).merge_queue) == 0
    )
    error_message = "Bind the required check to the selected app without adding a queue."
  }
}

run "queue_only" {
  command = plan
  module { source = "./modules/repository-ruleset" }
  variables {
    name       = "Queue"
    repository = "sample"
    branch     = "~DEFAULT_BRANCH"
    queue = {
      check_response_timeout_minutes    = 45
      grouping_strategy                 = "ALLGREEN"
      max_entries_to_build              = 3
      max_entries_to_merge              = 2
      merge_method                      = "SQUASH"
      min_entries_to_merge              = 1
      min_entries_to_merge_wait_minutes = 4
    }
  }
  assert {
    condition = (
      one(one(github_repository_ruleset.this.rules).merge_queue).max_entries_to_build == 3 &&
      one(one(github_repository_ruleset.this.rules).merge_queue).check_response_timeout_minutes == 45 &&
      length(one(github_repository_ruleset.this.rules).required_status_checks) == 0
    )
    error_message = "Queue configuration must retain the chosen concurrency and timeout."
  }
}

run "reject_empty_ruleset" {
  command = plan
  module { source = "./modules/repository-ruleset" }
  variables {
    name       = "Empty"
    repository = "sample"
    branch     = "~DEFAULT_BRANCH"
  }
  expect_failures = [github_repository_ruleset.this]
}

run "organization_policy" {
  command = plan
  module { source = "./modules/organization" }
  variables {
    billing_email                 = "billing@example.org"
    baseline_name                 = "History"
    default_repository_permission = "read"
    repository_creation           = { public = false, private = true, internal = false }
  }
  assert {
    condition = (
      github_organization_settings.this.members_can_create_private_repositories &&
      !github_organization_settings.this.members_can_create_public_repositories &&
      !github_organization_settings.this.members_can_fork_private_repositories &&
      !github_organization_settings.this.members_can_create_pages &&
      !github_organization_settings.this.members_can_create_public_pages &&
      !github_organization_settings.this.members_can_create_private_pages
    )
    error_message = "Preserve repository creation permissions and prevent members from forking private repositories or creating public or private Pages sites."
  }
  assert {
    condition = (
      one(github_organization_ruleset.baseline.rules).non_fast_forward &&
      one(github_organization_ruleset.baseline.rules).deletion &&
      one(one(github_organization_ruleset.baseline.rules).pull_request).required_approving_review_count == 0 &&
      one(one(github_organization_ruleset.baseline.rules).pull_request).required_review_thread_resolution &&
      length(github_organization_ruleset.baseline.bypass_actors) == 0 &&
      one(one(one(github_organization_ruleset.baseline.conditions).ref_name).include) == "~DEFAULT_BRANCH"
    )
    error_message = "Require pull requests with resolved review threads and zero approvals on protected default branches."
  }
}

run "selected_actions" {
  command = plan
  module { source = "./modules/actions-permissions" }
  variables {
    organization       = "example"
    patterns           = ["example/demo@1111111111111111111111111111111111111111"]
    allow_github_owned = false
  }
  assert {
    condition = (
      github_actions_organization_permissions.this.sha_pinning_required &&
      github_actions_organization_permissions.this.allowed_actions == "selected" &&
      !one(github_actions_organization_permissions.this.allowed_actions_config).verified_allowed &&
      one(one(github_actions_organization_permissions.this.allowed_actions_config).patterns_allowed) == one(var.patterns) &&
      github_actions_organization_workflow_permissions.this.default_workflow_permissions == "read" &&
      !github_actions_organization_workflow_permissions.this.can_approve_pull_request_reviews
    )
    error_message = "Allow pinned actions with a read-only workflow default and no PR approval."
  }
}

run "reject_floating_action" {
  command = plan
  module { source = "./modules/actions-permissions" }
  variables {
    organization       = "example"
    patterns           = ["example/demo@main"]
    allow_github_owned = true
  }
  expect_failures = [var.patterns]
}

run "private_actions_access" {
  command = plan
  module { source = "./modules/private-actions-access" }
  variables {
    repositories             = ["app", "tools"]
    shared_with_organization = ["tools"]
  }
  assert {
    condition = (
      output.access_levels == { app = "none", tools = "organization" } &&
      alltrue([for name, policy in github_actions_repository_access_level.this : policy.repository == name])
    )
    error_message = "Only the named provider may share actions and reusable workflows with the organization."
  }
}

run "reject_unknown_actions_provider" {
  command = plan
  module { source = "./modules/private-actions-access" }
  variables {
    repositories             = ["app"]
    shared_with_organization = ["other"]
  }
  expect_failures = [var.shared_with_organization]
}
