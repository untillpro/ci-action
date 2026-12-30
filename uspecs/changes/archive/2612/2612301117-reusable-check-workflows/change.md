---
change_id: 2612301104-reusable-check-workflows
type: ci
scope: [workflows]
issue_url: https://untill.atlassian.net/jira/browse/AIR-5599
---

# Change request: Reusable workflow for the actionlint and zizmor checks

Refs:

- [AIR-5599: ci-action: move actionlint and zizmor checks to a reusable workflow for airs-bp3 and voedger](./issue-AIR-5599.md)

## Why

The same actionlint and zizmor checks are copied into ci-action, airs-bp3 and voedger. Each tool update must be made three times, and a missed copy leaves a repository with outdated checks.

## What

One shared workflow provides the checks of GitHub Actions files:

- A repository gets both checks with one call, and a finding in either check fails the caller's run
- The check steps and the tool versions are defined in one place, so one update reaches every caller that follows `main`
- The checks examine the calling repository with its own actionlint and zizmor configuration
- The checks need only read access to repository contents, and the caller decides when they run
- ci-action checks itself through the same shared workflow and keeps its script tests
- The shared Go CI workflows stay unchanged, so their callers do not get the new checks automatically

## How

Decisions:

- Move the two jobs without changes to their tools, versions, names or runner, because the copies in the three repositories are identical
- Give the shared workflow no inputs and no secrets. A repository adjusts the checks only through its own configuration files
- Keep the tool configuration files in each repository. The shared workflow supplies no default configuration
- Call the shared workflow in ci-action by its local path, so a pull request that changes the checks is tested with its own version of them
- Recommend `@main` to callers, so a tool update needs no change in their repositories. The accepted tradeoff is that a new tool version can report new findings in a caller without a change there
- Verify the workflow with the checks of the ci-action pull request, including a temporary finding for each tool that must fail the run. Remove the findings before the merge

Assumptions:

- The checkout and the token in a called workflow belong to the calling repository, also when that repository is private. The first run in airs-bp3 (AIR-5600) confirms this

Out of scope:

- Automatic updates of the actionlint and zizmor versions. Dependabot updates only the actions
- Branch rules that make the checks required. No default branch of the three repositories requires a status check now, so the new check names block no pull request

References:

- [current definition of both checks](../../../../../.github/workflows/check.yml)
- [established local call of a shared workflow](../../../../../.github/workflows/ci_pr.yml)
- [caller permissions and pinning rules](../../../../../README.md)
- [actionlint exceptions of ci-action](../../../../../.github/actionlint.yaml)
- [zizmor policy of ci-action](../../../../../.github/zizmor.yml)
- [action update rules](../../../../../.github/dependabot.yml)
- [GitHub rules for the context and token of a called workflow](https://docs.github.com/en/actions/reference/workflows-and-actions/reusing-workflow-configurations)

## Provisioning and configuration

### Shared workflow

- [x] create: [workflows/check_workflows.yml](../../../../../.github/workflows/check_workflows.yml) (manual edit - no CLI available)
  - add: `workflow_call` as the only trigger, without inputs, secrets or a concurrency group
  - add: `permissions: {}` at the top level
  - add: the `actionlint` and `zizmor` jobs moved from `check.yml` without changes, each with `contents: read` and its 5-minute timeout

### ci-action checks

- [x] update: [workflows/check.yml](../../../../../.github/workflows/check.yml) (manual edit - no CLI available)
  - remove: the `actionlint` and `zizmor` jobs
  - add: one job that calls `./.github/workflows/check_workflows.yml` with `contents: read`, and the same explained `self-repository` exception as in `ci_pr.yml`
  - keep: the triggers, the concurrency group and the `script-tests` job

## Construction

- [x] update: [README.md](../../../../../README.md)
  - add: `check_workflows.yml` to the table of caller permissions, with `contents: read` and no secret
  - add: a `check_workflows.yml` section with its two checks, the configuration files that it reads from the calling repository, and the rule that a finding fails the run
  - add: a caller example for pull requests and pushes to `main`, without path filters, with its own concurrency group and `@main`
  - add: the reason for no path filters: if a required check is skipped by a filter, the pull request cannot be merged
  - add: the form of the check names, `<caller job name> / actionlint` and `<caller job name> / zizmor`, for branch rules
