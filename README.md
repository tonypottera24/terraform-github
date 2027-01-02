# Terraform modules for GitHub

Use these child modules from a configuration that owns the GitHub provider,
state, resource inventory and import history. The repository root pins the
toolchain for tests and provisions no resources.

| Module | Scope |
| --- | --- |
| [repository](modules/repository/main.tf) | One repository, its visibility, collaboration features and merge settings |
| [repository-ruleset](modules/repository-ruleset/main.tf) | One active branch ruleset with history protection, required pull requests, checks or a merge queue |
| [organization](modules/organization/main.tf) | Member repository and Pages permissions, default branch history protection and required pull requests |
| [actions-permissions](modules/actions-permissions/main.tf) | Selected actions, commit pinning and read-only default workflow permissions across an organization |
| [private-actions-access](modules/private-actions-access/main.tf) | Access to actions and reusable workflows from private repositories |

## Use a module

Set the provider owner explicitly. Pin the source to a reviewed full commit ID
in place of FULL_COMMIT_ID. Choose a provider version in the root configuration
and commit its lock file. The modules require integrations/github 6.13.0 or
newer. The test suite uses Terraform 1.17.2 and provider 6.13.0.

```hcl
module "example" {
  source = "git::ssh://git@github.com/tonypottera24/terraform-github.git//modules/repository?ref=FULL_COMMIT_ID"
  name   = "example"
}
```

A new repository defaults to private with auto-merge and branch cleanup enabled.
Issues are enabled by default. Projects, wikis and template mode are disabled.
Earlier revisions enabled Projects on every repository. When upgrading or
importing, set `has_projects = true` for repositories that need Projects.
Review `has_issues` and `is_template` for repositories with different settings.
Also check visibility, wiki, archive and merge settings before adoption.

The repository module allows only merge commits to preserve the original
commits and their SHAs on the base branch. Upgrading disables squash and
rebase merging on existing repositories. Before upgrading, check that branch
rules allow merge commits and that any merge queue uses `MERGE`.

Use separate calls for independently managed rulesets.
Check contexts map to trusted app IDs. The ruleset module supports one included
branch and no bypass actors or exclusions. Set `protect_history = true` to block
deletion and force pushes, either on its own or alongside checks and a queue.
It defaults to false. Set `require_pull_request = true` to require a pull
request independently of checks or history protection. It defaults to false.

The organization baseline requires pull requests on the default branch of
every repository. Before upgrading, move any direct pushes to topic branches
and merge them through pull requests. Wherever either module requires a pull
request, all review threads must be resolved before merging. Check open pull
requests for unresolved threads before upgrading. Both modules require zero
approvals and grant no bypasses. Existing checks and merge queues still apply.

The organization module disables forking of private repositories for all
members, independently of their permission to create repositories. Earlier
revisions left this setting unmanaged. Before upgrading, check whether the
organization relies on private forks and review the plan for this change.

The organization module also prevents members from creating GitHub Pages
sites. It sets the general, public and private site creation permissions to
false. Earlier revisions ignored these permissions. Check whether members
need to publish new sites before adopting this revision.

The organization module expects the current billing email for the provider.
It ignores subsequent billing, profile and security setting changes.
The Actions module applies to all repositories of the configured owner.
Use the same organization slug as the provider owner. Keep action permissions
and organization settings under one state owner each.

### Share private actions and workflows

Pass the names of private repositories to `private-actions-access`. By
default, only workflows in the same repository can use its actions and
reusable workflows. For an organization, list the repositories that provide
shared components in `shared_with_organization`. This grants access to other
private repositories in that organization. Omit the list for a personal
account. Keep public repositories out of both sets.

Import each existing policy by repository name. Before removing a provider
from the sharing list, check its callers. Removing it resets access to `none`.

### Adopt existing resources

For existing resources, import their current IDs and compare the full plan to
the intended scope. Resolve unexpected changes before applying. Keep real
inventories, credentials, plans, state and deployment logs outside this repository.

## Verify locally

Run from the repository root. Tests plan against a mocked GitHub provider with
synthetic inputs. No GitHub token or cloud login is needed.

```sh
terraform fmt -check -recursive
terraform init -backend=false -lockfile=readonly
terraform validate
terraform test
```
