# ci-action: run actionlint and zizmor in the Validate code job of the shared CI

- URL: https://untill.atlassian.net/browse/AIR-5602
- ID: AIR-5602
- State: in-progress
- Author: Denis Gribanov
- Labels: none
- Parent: AIR-5588

## Problem

A repository that uses the shared CI needs a second workflow to get the security checks for its build automation. This workflow must be added and maintained in each repository separately.

## Cause

The shared CI does not contain these checks. They are only in the separate shared workflow from AIR-5599.

## Technical details

The `Validate code` job is in [ci.yml](https://github.com/untillpro/ci-action/blob/4cdb717a8a3f2823d846d6cc58edd7763815d03d/.github/workflows/ci.yml). The check steps are in [check_workflows.yml](https://github.com/untillpro/ci-action/blob/4cdb717a8a3f2823d846d6cc58edd7763815d03d/.github/workflows/check_workflows.yml). This issue replaces the AIR-5599 decisions to have a separate shared workflow and to keep the checks out of `ci.yml` and `ci_pr.yml`.

### What

- Add the actionlint and zizmor steps directly to the `Validate code` job of `ci.yml`, with the current tool versions and options
- Run the steps for every caller, without an input that enables or disables them
- Run each tool if the checkout has files for it: workflows for actionlint, workflows or actions for zizmor. Run it also when an earlier step or the other tool fails, but not in a cancelled run
- Check the calling repository with its own `.github/actionlint.yaml` and `.github/zizmor.yml`
- Do not pass `reporeading_token` to the checks. Keep `contents: read` for the job
- Delete `check_workflows.yml`
- Rename `check.yml` to `ci-action-check.yml`, and replace its call to `check_workflows.yml` with a call to `ci.yml` by local path. Pass the automatic `GITHUB_TOKEN` as `reporeading_token`. Keep the `script-tests` job
- In `detect_language.sh`, detect a repository without Go and Node.js code that provides GitHub Actions as `github_actions`. Without this, `Validate code` fails for ci-action. A repository with no detected language still fails
- In `README.md`, remove `check_workflows.yml`, and describe the checks in `ci.yml` and the configuration files that a caller needs

Note: voedger must stop calling `check_workflows.yml` (AIR-5603) before this merge. After the merge, a workflow that still calls it fails. airs-bp3 does not call it. It has its own copy of the checks, which AIR-5600 deletes.

Note: `Run tests (Go)` starts only after `Validate code` passes. A finding, or a new security advisory for a used action, also stops the Go tests and each deployment that waits for the CI.

### Before the merge

AIR-5604 fixes the findings of airc-backoffice2, web-portals, airc-ticket-layouts and dynobuffers. AIR-5600 describes the preparation of `rc` and `release` in airs-bp3. Complete both before this merge.

On 30 December 2026, only the `main` branches of airs-bp3 and voedger pass both tools. The CI of these callers fails after the merge until their findings are resolved:

- airc-backoffice2 and web-portals: `main`, `rc` and `release`
- airc-ticket-layouts and dynobuffers: `main` and pull requests
- airs-bp3: `rc` and `release`, which do not have the workflow changes and the tool configuration from `main`. A deployment from these branches stops
- Open pull requests with a branch that does not have the workflow changes from `main`

### Acceptance criteria

- `Validate code` runs actionlint and zizmor on the calling repository in each run that has files to check
- A finding of either tool fails the job, and one run shows the findings of both tools
- `check_workflows.yml` does not exist, and no file of ci-action refers to it, except the archived plans
- `ci-action-check.yml` runs `Validate code` on ci-action, and the check passes
- The check steps and the tool versions are defined only in `ci.yml`
- `Validate code` still fails for a repository with no detected language
