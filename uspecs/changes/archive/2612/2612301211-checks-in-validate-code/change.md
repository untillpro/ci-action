---
change_id: 2612301153-checks-in-validate-code
type: ci
scope: [workflows]
breaking: true
issue_url: https://untill.atlassian.net/browse/AIR-5602
---

# Change request: Actionlint and zizmor checks in the shared CI

Refs:

- [AIR-5602: ci-action: run actionlint and zizmor in the Validate code job of the shared CI](./issue-AIR-5602.md)

## Why

A repository that uses the shared CI needs a second workflow to check its GitHub Actions files with actionlint and zizmor. With the checks in the shared CI, every caller gets them without its own workflow.

## What

The code validation of the shared CI also checks the GitHub Actions files of the calling repository:

- Every caller gets both checks, without a setting, whenever its checkout has files for the tool
- A finding of either tool fails the code validation, and one run shows the findings of both tools, also when another validation step fails
- A finding also stops the Go tests and the deployments that wait for the CI
- The checks use the configuration of the calling repository, run with read-only access and do not receive the private repository token
- The separate shared check workflow is removed, and its callers must stop using it before the merge
- ci-action checks its own files through the same shared CI, so the steps and tool versions are in one place

## How

Decisions:

- Put the steps directly in the code validation job, not in a shared action. The steps are then visible separately in the run log
- Check ci-action with its own shared CI, called by local path. A pull request that changes the shared CI is then tested with its own version of it
- Detect a repository that provides GitHub Actions, but has no Go or Node.js code, as a separate language, so its validation can pass. A repository with no detected language still fails, so a wrong detection does not skip the tests silently
- Use the automatic token of the run for ci-action, because the repository is public and pull requests from forks get no other secrets
- Decide from the files in the checkout whether a tool runs, in the condition of its step. If the checkout fails, there are no files, so the tools do not run
- Let the checks use the existing checkout, so for a pull request they examine its head commit, not the merge result
- Merge only after voedger stops calling the separate workflow (AIR-5603)
- Verify the steps in the ci-action pull request: without findings, and with a temporary finding for each tool. Verify the Go path in a draft pull request of a caller that refers to the candidate revision

Assumptions:

- The callers have no Git submodules with workflows or actions. The checkout includes submodules, so zizmor would also examine their files. airs-bp3 and voedger have no submodules

Out of scope:

- Changes to the tools, their versions or their options
- Fixes of the findings in the calling repositories. The issue lists the branches that fail now
- Isolation of the checks from the pull request files. The zizmor action starts Python in the checkout, so a pull request can run its own code in this job. All callers use `pull_request`, which gives no secrets to forks

References:

- [code validation job and its checkout](../../../../../.github/workflows/ci.yml)
- [workflow that checks ci-action itself](../../../../../.github/workflows/ci-action-check.yml)
- [definition of both checks before this change](https://github.com/untillpro/ci-action/blob/4cdb717a8a3f2823d846d6cc58edd7763815d03d/.github/workflows/check_workflows.yml)
- [language detection of the validation](../../../../../scripts/detect_language.sh)
- [start of the zizmor action](https://github.com/zizmorcore/zizmor-action/blob/v0.9.2/action.sh)

## Provisioning and configuration

- [x] update: [workflows/ci.yml](../../../../../.github/workflows/ci.yml) (manual edit - no CLI available)
  - add: actionlint and zizmor steps at the end of `validate-code`, with the versions and options of `check_workflows.yml`
  - add: a condition for each tool that requires files to check and ignores earlier failures, but not a cancelled run
- [x] rename: `check.yml` to [workflows/ci-action-check.yml](../../../../../.github/workflows/ci-action-check.yml) (manual edit - no CLI available)
  - update: replace the call to `check_workflows.yml` with a call to `ci.yml`
  - keep: the triggers, the concurrency group and the `script-tests` job
- [x] delete: `.github/workflows/check_workflows.yml`

## Construction

- [x] update: [scripts/detect_language.sh](../../../../../scripts/detect_language.sh)
  - add: language `github_actions` for a repository without Go and Node.js code that has an `action.yml` or `action.yaml` outside hidden folders
  - update: use one function for both file searches
- [x] update: [README.md](../../../../../README.md)
  - remove: the `check_workflows.yml` section and its row in the table of caller permissions
  - add: the actionlint and zizmor steps to the description of `Validate code`, and the effect of a finding on the Go tests
  - add: the configuration files that a caller needs, with the reason for the `ref-pin` policy
  - update: `detect_language.sh` also detects a repository that provides GitHub Actions
  - fix: the caller examples use `pull_request` and minimum permissions, so that they pass the new checks
