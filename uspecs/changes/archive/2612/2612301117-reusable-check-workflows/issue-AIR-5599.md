# ci-action: move actionlint and zizmor checks to a reusable workflow for airs-bp3 and voedger

- URL: https://untill.atlassian.net/jira/browse/AIR-5599
- ID: AIR-5599
- State: in-progress
- Author: Denis Gribanov
- Labels: none
- Parent: AIR-5588

## Problem

The same security checks for build automation are copied into three repositories. Each tool update must be made three times, and a missed copy leaves a repository with outdated checks.

## Cause

ci-action has no shared workflow for these checks, so each repository defines its own.

## Technical details

The `actionlint` and `zizmor` jobs are identical in [check.yml](https://github.com/untillpro/ci-action/blob/654a5c51b0c0403eb6237c6ace677039294196bf/.github/workflows/check.yml) of ci-action, [check_workflows.yml](https://github.com/untillpro/airs-bp3/blob/28a072e025ce44a836512a5875c8819ef51875d0/.github/workflows/check_workflows.yml) of airs-bp3 and [check-workflows.yml](https://github.com/voedger/voedger/blob/41aa0acfdcc2f864b8c6b9046e7e018540d36ebf/.github/workflows/check-workflows.yml) of voedger. AIR-5600 (airs-bp3) and AIR-5601 (voedger) replace their jobs with a call to the new workflow.

### What

- Add the reusable workflow `.github/workflows/check_workflows.yml` with the `actionlint` and `zizmor` jobs of `check.yml`
- Keep the check steps and the versions of actionlint, zizmor and their actions only in this workflow
- Check the calling repository with its own `.github/actionlint.yaml` and `.github/zizmor.yml`
- Give each job only `contents: read`
- Set no triggers and no concurrency group in the reusable workflow. The caller workflows set them
- In `check.yml`, replace the two jobs with a call to the new workflow, as `ci_pr.yml` calls `ci.yml`. Keep the `script-tests` job
- In `README.md`, describe the new workflow, its caller permission `contents: read` and a caller example without path filters
- Do not add the checks to `ci.yml` and `ci_pr.yml`

Note: The checks are not part of `ci.yml` and `ci_pr.yml` for these reasons:

- voedger skips its CI for pull requests that change only `pkg/istorage/**`. A required check in this CI would block these pull requests
- In airs-bp3, the CI starts only after the Fiscalcloud check passes
- airc-backoffice2, airc-ticket-layouts, dynobuffers and web-portals also call `ci.yml` at `@main`. They would get the checks at the merge

### Acceptance criteria

- `check.yml` runs actionlint and zizmor through `check_workflows.yml`, and a finding fails the check
- No other workflow of ci-action contains the check steps or the tool versions
- `ci.yml` and `ci_pr.yml` stay unchanged
